const zlib = require('node:zlib');

const BROWSER_USER_AGENT =
  'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36';

const ROMAN_MONTHS = ['I', 'II', 'III', 'IV', 'V', 'VI', 'VII', 'VIII', 'IX', 'X', 'XI', 'XII'];

const POLISH_MONTHS = {
  stycznia: 1,
  lutego: 2,
  marca: 3,
  kwietnia: 4,
  maja: 5,
  czerwca: 6,
  lipca: 7,
  sierpnia: 8,
  wrzesnia: 9,
  'września': 9,
  pazdziernika: 10,
  'października': 10,
  listopada: 11,
  grudnia: 12,
};

function decodeHtmlEntities(str) {
  return str
    .replace(/&nbsp;/g, ' ')
    .replace(/&amp;/g, '&')
    .replace(/&lt;/g, '<')
    .replace(/&gt;/g, '>')
    .replace(/&quot;/g, '"')
    .replace(/&#39;/g, "'")
    .replace(/&#(\d+);/g, (_, code) => String.fromCharCode(Number(code)))
    .replace(/&#x([0-9a-fA-F]+);/g, (_, hex) => String.fromCharCode(parseInt(hex, 16)));
}

function stripTags(html) {
  return decodeHtmlEntities(html.replace(/<[^>]+>/g, ''))
    .replace(/\s+/g, ' ')
    .trim();
}

function isAllowedTpkomUrl(rawUrl) {
  let parsed;
  try {
    parsed = new URL(rawUrl);
  } catch {
    return { ok: false, error: 'Nieprawidłowy format adresu URL.' };
  }
  if (parsed.protocol !== 'https:' && parsed.protocol !== 'http:') {
    return { ok: false, error: 'Dozwolone są tylko adresy http:// lub https://.' };
  }
  const host = parsed.hostname.toLowerCase();
  if (host !== 'tp-kom.pl' && !host.endsWith('.tp-kom.pl')) {
    return {
      ok: false,
      error: 'Ze względów bezpieczeństwa dozwolone są tylko linki z domeny tp-kom.pl.',
    };
  }
  return { ok: true, url: parsed.toString() };
}

async function fetchTpkomHtml(rawUrl) {
  const check = isAllowedTpkomUrl(rawUrl);
  if (!check.ok) {
    throw new Error(check.error);
  }
  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), 25000);
  try {
    const res = await fetch(check.url, {
      method: 'GET',
      redirect: 'follow',
      signal: controller.signal,
      headers: {
        'User-Agent': BROWSER_USER_AGENT,
        Accept: 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
        'Accept-Language': 'pl-PL,pl;q=0.9,en;q=0.5',
      },
    });
    if (!res.ok) {
      throw new Error(`Serwer TP-KOM zwrócił błąd HTTP ${res.status}.`);
    }
    const finalCheck = isAllowedTpkomUrl(res.url || check.url);
    if (!finalCheck.ok) {
      throw new Error('Przekierowanie poza domenę tp-kom.pl zostało zablokowane.');
    }
    const buf = Buffer.from(await res.arrayBuffer());
    if (buf.length > 12 * 1024 * 1024) {
      throw new Error('Pobrany plik HTML przekracza limit 12 MB.');
    }
    const html = buf.toString('utf8');
    if (html.length < 500 || html.includes('Brak dostepu')) {
      throw new Error('Serwer TP-KOM nie zwrócił poprawnego dokumentu harmonogramu.');
    }
    return { html, finalUrl: res.url || check.url, bytes: buf.length };
  } catch (err) {
    if (err.name === 'AbortError') {
      throw new Error('Przekroczono czas oczekiwania na pobranie strony z tp-kom.pl.');
    }
    throw err;
  } finally {
    clearTimeout(timeout);
  }
}

/**
 * Pure-Node PNG decoder supporting 8-bit RGB (colorType 2) and RGBA (colorType 6).
 */
function decodePngRgb(base64Data) {
  const buf = Buffer.from(base64Data, 'base64');
  const sig = [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a];
  for (let i = 0; i < 8; i++) {
    if (buf[i] !== sig[i]) throw new Error('Nieprawidłowa sygnatura PNG w tle strony.');
  }

  let offset = 8;
  let width = 0;
  let height = 0;
  let bitDepth = 0;
  let colorType = 0;
  const idatChunks = [];

  while (offset + 8 <= buf.length) {
    const length = buf.readUInt32BE(offset);
    const type = buf.toString('ascii', offset + 4, offset + 8);
    const dataStart = offset + 8;
    const dataEnd = dataStart + length;
    if (type === 'IHDR') {
      width = buf.readUInt32BE(dataStart);
      height = buf.readUInt32BE(dataStart + 4);
      bitDepth = buf[dataStart + 8];
      colorType = buf[dataStart + 9];
    } else if (type === 'IDAT') {
      idatChunks.push(buf.subarray(dataStart, dataEnd));
    } else if (type === 'IEND') {
      break;
    }
    offset = dataEnd + 4;
  }

  if (bitDepth !== 8 || (colorType !== 2 && colorType !== 6)) {
    throw new Error(`Nieobsługiwany format PNG tła (bitDepth=${bitDepth}, colorType=${colorType}).`);
  }

  const bpp = colorType === 6 ? 4 : 3;
  const stride = width * bpp;
  const raw = zlib.inflateSync(Buffer.concat(idatChunks));
  const out = Buffer.allocUnsafe(height * stride);

  function paeth(a, b, c) {
    const p = a + b - c;
    const pa = Math.abs(p - a);
    const pb = Math.abs(p - b);
    const pc = Math.abs(p - c);
    if (pa <= pb && pa <= pc) return a;
    if (pb <= pc) return b;
    return c;
  }

  for (let y = 0; y < height; y++) {
    const rowStart = y * (stride + 1);
    const filter = raw[rowStart];
    const outRow = y * stride;
    const prevRow = (y - 1) * stride;
    for (let x = 0; x < stride; x++) {
      const val = raw[rowStart + 1 + x];
      const left = x >= bpp ? out[outRow + x - bpp] : 0;
      const up = y > 0 ? out[prevRow + x] : 0;
      const upLeft = y > 0 && x >= bpp ? out[prevRow + x - bpp] : 0;
      let recon = val;
      if (filter === 1) recon = (val + left) & 0xff;
      else if (filter === 2) recon = (val + up) & 0xff;
      else if (filter === 3) recon = (val + ((left + up) >> 1)) & 0xff;
      else if (filter === 4) recon = (val + paeth(left, up, upLeft)) & 0xff;
      out[outRow + x] = recon;
    }
  }

  return { width, height, bpp, data: out };
}

function parseCssMaps(html) {
  const xMap = new Map();
  const yMap = new Map();
  const wMap = new Map();
  const hMap = new Map();

  const styleRe = /<style[^>]*>([\s\S]*?)<\/style>/gi;
  let m;
  while ((m = styleRe.exec(html)) !== null) {
    const css = m[1];
    for (const r of css.matchAll(/\.(x[0-9a-f]+)\{left:(-?[\d.]+)px;?\}/g)) {
      xMap.set(r[1], parseFloat(r[2]));
    }
    for (const r of css.matchAll(/\.(y[0-9a-f]+)\{bottom:(-?[\d.]+)px;?\}/g)) {
      yMap.set(r[1], parseFloat(r[2]));
    }
    for (const r of css.matchAll(/\.(w[0-9a-f]+)\{width:(-?[\d.]+)px;?\}/g)) {
      wMap.set(r[1], parseFloat(r[2]));
    }
    for (const r of css.matchAll(/\.(h[0-9a-f]+)\{height:(-?[\d.]+)px;?\}/g)) {
      hMap.set(r[1], parseFloat(r[2]));
    }
  }
  return { xMap, yMap, wMap, hMap };
}

function getClassMetric(classes, prefix, map) {
  for (const cls of classes) {
    if (cls.startsWith(prefix) && map.has(cls)) {
      return map.get(cls);
    }
  }
  return null;
}

function parsePageCells(pageHtml, cssMaps) {
  const { xMap, yMap, wMap, hMap } = cssMaps;

  // Page dimensions from <div id="pfN" class="pf w0 h0" ...>
  const pfClassMatch = pageHtml.match(/^<div id="pf[0-9a-f]+" class="([^"]+)"/);
  const pfClasses = pfClassMatch ? pfClassMatch[1].split(/\s+/) : [];
  const pageW = getClassMetric(pfClasses, 'w', wMap) || 841.92;
  const pageH = getClassMetric(pfClasses, 'h', hMap) || 595.32;

  // Background image
  const imgMatch = pageHtml.match(/<img[^>]*class="bi[^"]*"[^>]*src="data:image\/png;base64,([^"]+)"/);
  const bgPngBase64 = imgMatch ? imgMatch[1] : null;

  // Walk divs to associate .t lines with their enclosing .c container (if any)
  const cells = [];
  const cRe = /<div class="c ([^"]+)">([\s\S]*?)(?=<div class="c |<div class="pi"|$)/g;
  let cm;
  while ((cm = cRe.exec(pageHtml)) !== null) {
    const classes = cm[1].split(/\s+/);
    const left = getClassMetric(classes, 'x', xMap);
    const bottom = getClassMetric(classes, 'y', yMap);
    const width = getClassMetric(classes, 'w', wMap);
    const height = getClassMetric(classes, 'h', hMap);
    if (left === null || bottom === null || width === null || height === null) continue;

    const inner = cm[2];
    const lines = [];
    const tRe = /<div class="t ([^"]+)">([\s\S]*?)<\/div>/g;
    let tm;
    while ((tm = tRe.exec(inner)) !== null) {
      const tClasses = tm[1].split(/\s+/);
      const tLeft = getClassMetric(tClasses, 'x', xMap) ?? 0;
      const tBottom = getClassMetric(tClasses, 'y', yMap) ?? 0;
      const tHeight = getClassMetric(tClasses, 'h', hMap) ?? 0;
      const text = stripTags(tm[2]);
      if (!text) continue;
      lines.push({
        text,
        relLeft: tLeft,
        relBottom: tBottom,
        absLeft: left + tLeft,
        absBottom: bottom + tBottom,
        rawHeight: tHeight,
      });
    }
    cells.push({
      left,
      bottom,
      width,
      height,
      centerX: left + width / 2,
      centerY: bottom + height / 2,
      lines,
      text: lines.map((l) => l.text).join(' ').replace(/\s+/g, ' ').trim(),
    });
  }

  return { pageW, pageH, bgPngBase64, cells };
}

function groupByY(items, tolerance = 3.0) {
  const sorted = [...items].sort((a, b) => b.bottom - a.bottom);
  const groups = [];
  for (const item of sorted) {
    const existing = groups.find((g) => Math.abs(g.bottom - item.bottom) <= tolerance);
    if (existing) {
      existing.items.push(item);
    } else {
      groups.push({ bottom: item.bottom, items: [item] });
    }
  }
  return groups;
}

function classifyHighlight(png, pageW, pageH, cell, line) {
  if (!png) return { isBio: false, isTree: false };
  const scaleX = png.width / pageW;
  const scaleY = png.height / pageH;

  // Sample tightly behind the digits themselves (1-2 chars wide) and vertically in [absBottom+1, absBottom+5.5]
  const estTextW = Math.max(4.5, line.text.length * 3.8);
  const cssX0 = Math.max(cell.left + 1.0, line.absLeft - 0.5);
  const cssX1 = Math.min(cell.left + cell.width - 1.0, line.absLeft + estTextW + 0.5);
  const cssYBottom = line.absBottom + 1.0;
  const cssYTop = line.absBottom + 5.5;

  const px0 = Math.max(0, Math.floor(cssX0 * scaleX));
  const px1 = Math.min(png.width - 1, Math.ceil(cssX1 * scaleX));
  const py0 = Math.max(0, Math.floor((pageH - cssYTop) * scaleY));
  const py1 = Math.min(png.height - 1, Math.ceil((pageH - cssYBottom) * scaleY));

  let total = 0;
  let yellowCount = 0;
  let blueCount = 0;

  for (let py = py0; py <= py1; py++) {
    const rowOff = py * png.width * png.bpp;
    for (let px = px0; px <= px1; px++) {
      total++;
      const off = rowOff + px * png.bpp;
      const r = png.data[off];
      const g = png.data[off + 1];
      const b = png.data[off + 2];
      if (r > 200 && g > 200 && b < 110) {
        yellowCount++;
      } else if (r < 115 && g > 160 && b > 195) {
        blueCount++;
      }
    }
  }

  if (total === 0) return { isBio: false, isTree: false };
  const yellowRatio = yellowCount / total;
  const blueRatio = blueCount / total;
  return {
    isBio: yellowRatio >= 0.25 && yellowRatio > blueRatio,
    isTree: blueRatio >= 0.25 && blueRatio > yellowRatio,
  };
}

function extractMonthlyTable(cells, minX, maxX, png, pageW, pageH, detectHighlights) {
  const halfCells = cells.filter((c) => c.centerX >= minX && c.centerX < maxX);

  // Locate Roman month headers I..XII
  const romanCells = halfCells.filter((c) => ROMAN_MONTHS.includes(c.text.trim()));
  const headerGroups = groupByY(romanCells, 3.0);
  const headerRow = headerGroups.find((g) => {
    const labels = new Set(g.items.map((c) => c.text.trim()));
    return ROMAN_MONTHS.every((rm) => labels.has(rm));
  });
  if (!headerRow) {
    throw new Error('Nie znaleziono nagłówków miesięcy (I–XII) w tabeli harmonogramu.');
  }

  const monthCols = ROMAN_MONTHS.map((rm) => {
    const cell = headerRow.items.find((c) => c.text.trim() === rm);
    return {
      monthIndex: ROMAN_MONTHS.indexOf(rm),
      left: cell.left,
      right: cell.left + cell.width,
      centerX: cell.centerX,
    };
  });

  const firstMonthLeft = monthCols[0].left;
  const headerBottom = headerRow.bottom;

  // Data cells are strictly below the header row
  const dataCells = halfCells.filter((c) => c.bottom < headerBottom - 1.0 && c.text.length > 0);
  const rowGroups = groupByY(dataCells, 3.5);

  const rows = [];
  for (const rg of rowGroups) {
    const labelCells = rg.items
      .filter((c) => c.centerX < firstMonthLeft - 1.0)
      .sort((a, b) => a.left - b.left);
    const monthCells = rg.items.filter((c) => c.centerX >= firstMonthLeft - 2.0);

    // Skip footer/note rows that have no month cells
    if (monthCells.length < 6) continue;

    const label = labelCells.map((c) => c.text).join(' ').replace(/\s+/g, ' ').trim();
    const daysByMonth = Array.from({ length: 12 }, () => []);
    const bioByMonth = Array.from({ length: 12 }, () => []);
    const treesByMonth = Array.from({ length: 12 }, () => []);

    for (const mc of monthCells) {
      // Find closest month column
      let bestMonth = -1;
      let bestDist = Infinity;
      for (const col of monthCols) {
        const dist = Math.abs(mc.centerX - col.centerX);
        if (dist < bestDist) {
          bestDist = dist;
          bestMonth = col.monthIndex;
        }
      }
      if (bestMonth < 0 || bestDist > 20) continue;

      // Sort lines top-to-bottom (absBottom descending)
      const sortedLines = [...mc.lines].sort((a, b) => b.absBottom - a.absBottom);
      for (const line of sortedLines) {
        const nums = line.text.match(/\b([1-9]|[12]\d|3[01])\b/g);
        if (!nums) continue;
        const hl = detectHighlights
          ? classifyHighlight(png, pageW, pageH, mc, line)
          : { isBio: false, isTree: false };

        for (const numStr of nums) {
          const day = parseInt(numStr, 10);
          if (!daysByMonth[bestMonth].includes(day)) {
            daysByMonth[bestMonth].push(day);
          }
          if (hl.isBio && !bioByMonth[bestMonth].includes(day)) {
            bioByMonth[bestMonth].push(day);
          }
          if (hl.isTree && !treesByMonth[bestMonth].includes(day)) {
            treesByMonth[bestMonth].push(day);
          }
        }
      }
    }

    for (let m = 0; m < 12; m++) {
      daysByMonth[m].sort((a, b) => a - b);
      bioByMonth[m].sort((a, b) => a - b);
      treesByMonth[m].sort((a, b) => a - b);
    }

    rows.push({
      label,
      daysByMonth,
      bioByMonth,
      treesByMonth,
    });
  }

  return rows;
}

function parsePolishDatesToIso(text, year) {
  const results = [];
  const lower = text.toLowerCase();
  const re = /(\d{1,2})\s+([a-ząćęłńóśźż]+)/g;
  let m;
  while ((m = re.exec(lower)) !== null) {
    const day = parseInt(m[1], 10);
    const monthName = m[2];
    const month = POLISH_MONTHS[monthName];
    if (month && day >= 1 && day <= 31) {
      const iso = `${year}-${String(month).padStart(2, '0')}-${String(day).padStart(2, '0')}`;
      if (!results.includes(iso)) {
        results.push(iso);
      }
    }
  }
  results.sort();
  return results;
}

function extractBulkyTable(page2Cells, year) {
  const headerCell = page2Cells.find((c) => /dzień odbioru/i.test(c.text));
  if (!headerCell) {
    throw new Error('Nie znaleziono tabeli odpadów wielkogabarytowych na stronie 2.');
  }
  const dateColLeft = headerCell.left;
  const headerBottom = headerCell.bottom;

  const dataCells = page2Cells.filter((c) => c.bottom < headerBottom - 1.0 && c.text.length > 0);
  const rowGroups = groupByY(dataCells, 4.0);

  const rows = [];
  for (const rg of rowGroups) {
    const labelCell = rg.items.find((c) => c.centerX < dateColLeft - 1.0);
    const dateCell = rg.items.find((c) => c.centerX >= dateColLeft - 1.0);
    if (!labelCell || !dateCell) continue;
    const dates = parsePolishDatesToIso(dateCell.text, year);
    if (dates.length === 0) continue;
    rows.push({
      label: labelCell.text,
      dates,
    });
  }
  return rows;
}

function bumpVersion(currentVersion, targetYear) {
  const yearPrefix = `${targetYear}.`;
  if (typeof currentVersion === 'string' && currentVersion.startsWith(yearPrefix)) {
    const parts = currentVersion.split('.');
    const minor = parseInt(parts[1] || '0', 10);
    if (Number.isFinite(minor)) {
      return `${targetYear}.${minor + 1}`;
    }
  }
  return `${targetYear}.1`;
}

function isValidCalendarDate(year, month, day) {
  const d = new Date(Date.UTC(year, month - 1, day));
  return d.getUTCFullYear() === year && d.getUTCMonth() === month - 1 && d.getUTCDate() === day;
}

function validateDataset(data) {
  const errors = [];
  if (!data || typeof data !== 'object') {
    return ['Brak poprawnego obiektu JSON harmonogramu.'];
  }
  if (data.schemaVersion !== 1) {
    errors.push(`Nieobsługiwana schemaVersion: ${data.schemaVersion} (wymagane 1).`);
  }
  if (!Number.isInteger(data.year) || data.year < 2024 || data.year > 2100) {
    errors.push(`Nieprawidłowy rok: ${data.year}.`);
  }
  if (!data.version || typeof data.version !== 'string') {
    errors.push('Brak pola version.');
  }

  for (const field of ['t1Mixed', 't2Segregated', 't2Bio', 't2Trees']) {
    const table = data[field];
    if (!table || typeof table !== 'object' || Object.keys(table).length === 0) {
      errors.push(`Brak lub pusta tabela ${field}.`);
      continue;
    }
    for (const [key, months] of Object.entries(table)) {
      if (!Array.isArray(months) || months.length !== 12) {
        errors.push(`${field}.${key} musi mieć dokładnie 12 miesięcy.`);
        continue;
      }
      for (let m = 0; m < 12; m++) {
        if (!Array.isArray(months[m])) {
          errors.push(`${field}.${key}[${m}] nie jest tablicą.`);
          continue;
        }
        for (const day of months[m]) {
          if (!Number.isInteger(day) || !isValidCalendarDate(data.year, m + 1, day)) {
            errors.push(`Nieprawidłowa data ${data.year}-${m + 1}-${day} w ${field}.${key}.`);
          }
        }
      }
    }
  }

  if (!data.t3Bulky || typeof data.t3Bulky !== 'object' || Object.keys(data.t3Bulky).length === 0) {
    errors.push('Brak lub pusta tabela t3Bulky.');
  } else {
    for (const [key, dates] of Object.entries(data.t3Bulky)) {
      if (!Array.isArray(dates) || dates.length === 0) {
        errors.push(`t3Bulky.${key} jest puste.`);
        continue;
      }
      for (const iso of dates) {
        if (typeof iso !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(iso)) {
          errors.push(`Nieprawidłowy format daty "${iso}" w t3Bulky.${key}.`);
          continue;
        }
        const [y, m, d] = iso.split('-').map(Number);
        if (!isValidCalendarDate(y, m, d)) {
          errors.push(`Nieistniejąca data "${iso}" w t3Bulky.${key}.`);
        }
      }
    }
  }

  if (!Array.isArray(data.locations) || data.locations.length === 0) {
    errors.push('Brak listy miejscowości (locations).');
  } else {
    for (const loc of data.locations) {
      if (!data.t1Mixed?.[loc.t1Key]) {
        errors.push(`Miejscowość ${loc.id} wskazuje na nieistniejący klucz ${loc.t1Key}.`);
      }
      if (loc.t2Key && !data.t2Segregated?.[loc.t2Key]) {
        errors.push(`Miejscowość ${loc.id} wskazuje na nieistniejący klucz ${loc.t2Key}.`);
      }
      for (const t3k of loc.t3Keys || []) {
        if (!data.t3Bulky?.[t3k]) {
          errors.push(`Miejscowość ${loc.id} wskazuje na nieistniejący klucz ${t3k}.`);
        }
      }
    }
  }

  return errors;
}

function diffTable(oldTable, newTable) {
  const keys = new Set([...Object.keys(oldTable || {}), ...Object.keys(newTable || {})]);
  let changedCells = 0;
  const details = [];
  for (const key of keys) {
    const a = oldTable?.[key];
    const b = newTable?.[key];
    if (JSON.stringify(a) !== JSON.stringify(b)) {
      if (Array.isArray(a) && Array.isArray(b) && a.length === 12 && b.length === 12) {
        for (let m = 0; m < 12; m++) {
          if (JSON.stringify(a[m]) !== JSON.stringify(b[m])) {
            changedCells++;
            if (details.length < 8) {
              details.push(`${key} (${ROMAN_MONTHS[m]}): [${(a[m] || []).join(',')}] → [${(b[m] || []).join(',')}]`);
            }
          }
        }
      } else {
        changedCells++;
        if (details.length < 8) {
          details.push(`${key}: zmieniono wpisy`);
        }
      }
    }
  }
  return { changedCells, details };
}

function diffSchedules(oldSchedule, newSchedule) {
  const t1 = diffTable(oldSchedule?.t1Mixed, newSchedule?.t1Mixed);
  const t2 = diffTable(oldSchedule?.t2Segregated, newSchedule?.t2Segregated);
  const bio = diffTable(oldSchedule?.t2Bio, newSchedule?.t2Bio);
  const trees = diffTable(oldSchedule?.t2Trees, newSchedule?.t2Trees);
  const t3 = diffTable(oldSchedule?.t3Bulky, newSchedule?.t3Bulky);

  const totalChanges =
    t1.changedCells + t2.changedCells + bio.changedCells + trees.changedCells + t3.changedCells;

  return {
    previousVersion: oldSchedule?.version || null,
    nextVersion: newSchedule?.version || null,
    previousYear: oldSchedule?.year || null,
    nextYear: newSchedule?.year || null,
    totalDateChanges: totalChanges,
    breakdown: {
      t1Mixed: t1.changedCells,
      t2Segregated: t2.changedCells,
      t2Bio: bio.changedCells,
      t2Trees: trees.changedCells,
      t3Bulky: t3.changedCells,
    },
    sampleDiffs: [...t1.details, ...t2.details, ...bio.details, ...trees.details, ...t3.details].slice(0, 12),
  };
}

/**
 * Converts raw pdf2htmlEX HTML from TP-KOM into an EkoTarnowo schemaVersion=1 schedule JSON.
 */
function convertTpkomHtmlToSchedule(html, { sourceUrl, baseSchedule, versionOverride } = {}) {
  if (!baseSchedule) {
    throw new Error('Brak bazowego szablonu schedule.json do zmapowania miejscowości.');
  }
  const cssMaps = parseCssMaps(html);

  const pf1Idx = html.indexOf('<div id="pf1"');
  const pf2Idx = html.indexOf('<div id="pf2"');
  if (pf1Idx < 0 || pf2Idx < 0) {
    throw new Error('Plik HTML nie wygląda na standardowy dwustronicowy harmonogram pdf2htmlEX z TP-KOM.');
  }

  const pf1Html = html.slice(pf1Idx, pf2Idx);
  const pf2Html = html.slice(pf2Idx);

  const page1 = parsePageCells(pf1Html, cssMaps);
  const page2 = parsePageCells(pf2Html, cssMaps);

  // Detect year from header text
  const headerText = page1.cells.slice(0, 5).map((c) => c.text).join(' ');
  const yearMatch = headerText.match(/w\s+(20\d{2})\s*r\.?/i);
  const year = yearMatch ? parseInt(yearMatch[1], 10) : baseSchedule.year;

  // Detect hotline if present
  const hotlineMatch = headerText.match(/(\d{2}-\d{4}-\d{3})/);
  const hotlinePhone = hotlineMatch ? hotlineMatch[1] : baseSchedule.hotlinePhone;

  // Decode page 1 background PNG for BIO (yellow) and choinki (blue) highlights
  const page1Png = page1.bgPngBase64 ? decodePngRgb(page1.bgPngBase64) : null;

  const midX = page1.pageW / 2;
  const t1Rows = extractMonthlyTable(page1.cells, 0, midX, null, page1.pageW, page1.pageH, false);
  const t2Rows = extractMonthlyTable(page1.cells, midX, page1.pageW, page1Png, page1.pageW, page1.pageH, true);
  const t3Rows = extractBulkyTable(page2.cells, year);

  const warnings = [];
  const expectedT1 = Object.keys(baseSchedule.t1Mixed).length;
  const expectedT2 = Object.keys(baseSchedule.t2Segregated).length;
  const expectedT3 = Object.keys(baseSchedule.t3Bulky).length;

  if (t1Rows.length !== expectedT1) {
    warnings.push(`Tabela 1 (niesegregowane): wykryto ${t1Rows.length} wierszy zamiast ${expectedT1}.`);
  }
  if (t2Rows.length !== expectedT2) {
    warnings.push(`Tabela 2 (segregowane): wykryto ${t2Rows.length} wierszy zamiast ${expectedT2}.`);
  }
  if (t3Rows.length !== expectedT3) {
    warnings.push(`Tabela 3 (wielkogabarytowe): wykryto ${t3Rows.length} wierszy zamiast ${expectedT3}.`);
  }
  if (!page1Png) {
    warnings.push('Brak obrazu tła PNG na stronie 1 — nie udało się wykryć kolorów BIO i choinek.');
  }

  const t1Mixed = {};
  t1Rows.forEach((r, idx) => {
    t1Mixed[`T1_${idx + 1}`] = r.daysByMonth;
  });

  const t2Segregated = {};
  const t2Bio = {};
  const t2Trees = {};
  t2Rows.forEach((r, idx) => {
    const key = `T2_${idx + 1}`;
    t2Segregated[key] = r.daysByMonth;
    t2Bio[key] = r.bioByMonth;
    t2Trees[key] = r.treesByMonth;
  });

  const t3Bulky = {};
  t3Rows.forEach((r, idx) => {
    t3Bulky[`T3_${idx + 1}`] = r.dates;
  });

  const version = versionOverride || bumpVersion(baseSchedule.version, year);

  const dataset = {
    schemaVersion: 1,
    version,
    year,
    updatedAt: new Date().toISOString().replace(/\.\d{3}Z$/, 'Z'),
    sourceUrl: sourceUrl || baseSchedule.sourceUrl,
    hotlinePhone,
    hotlineExtensions: baseSchedule.hotlineExtensions,
    websiteUrl: baseSchedule.websiteUrl,
    t1Mixed,
    t2Segregated,
    t2Bio,
    t2Trees,
    t3Bulky,
    tpGroupA: baseSchedule.tpGroupA,
    tpGroupB: baseSchedule.tpGroupB,
    tpGroupC: baseSchedule.tpGroupC,
    locations: baseSchedule.locations,
    announcements: baseSchedule.announcements || [],
  };

  const validationErrors = validateDataset(dataset);
  const diff = diffSchedules(baseSchedule, dataset);

  // Count total dates for summary
  const countDates = (tbl) =>
    Object.values(tbl).reduce(
      (sum, arr) => sum + arr.reduce((s, m) => s + (Array.isArray(m) ? m.length : 1), 0),
      0
    );

  return {
    dataset,
    validationErrors,
    warnings,
    diff,
    summary: {
      year,
      version,
      t1Rows: t1Rows.length,
      t2Rows: t2Rows.length,
      t3Rows: t3Rows.length,
      t1Dates: countDates(t1Mixed),
      t2Dates: countDates(t2Segregated),
      bioDates: countDates(t2Bio),
      treeDates: countDates(t2Trees),
      bulkyDates: countDates(t3Bulky),
      rowLabels: {
        t1: t1Rows.map((r, i) => ({ key: `T1_${i + 1}`, label: r.label })),
        t2: t2Rows.map((r, i) => ({ key: `T2_${i + 1}`, label: r.label })),
        t3: t3Rows.map((r, i) => ({ key: `T3_${i + 1}`, label: r.label })),
      },
    },
  };
}

module.exports = {
  isAllowedTpkomUrl,
  fetchTpkomHtml,
  decodePngRgb,
  convertTpkomHtmlToSchedule,
  validateDataset,
  bumpVersion,
  diffSchedules,
};
