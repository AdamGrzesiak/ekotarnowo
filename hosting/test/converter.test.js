const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const {
  isAllowedTpkomUrl,
  isPdfBuffer,
  bumpVersion,
  validateDataset,
  convertTpkomHtmlToSchedule,
  convertTpkomPdfToSchedule,
} = require('../converter');

const baseSchedule = JSON.parse(
  fs.readFileSync(path.join(__dirname, '..', 'schedule.json'), 'utf8')
);

test('isAllowedTpkomUrl allows tp-kom.pl HTML/PDF and blocks arbitrary hosts', () => {
  assert.equal(isAllowedTpkomUrl('https://www.tp-kom.pl/wp-content/uploads/2026/01/test.html').ok, true);
  assert.equal(isAllowedTpkomUrl('https://www.tp-kom.pl/wp-content/uploads/2026/12/test.pdf').ok, true);
  assert.equal(isAllowedTpkomUrl('https://tp-kom.pl/harmonogram.html').ok, true);
  assert.equal(isAllowedTpkomUrl('https://evil.com/test.html').ok, false);
  assert.equal(isAllowedTpkomUrl('https://tp-kom.pl.evil.com/test.html').ok, false);
  assert.equal(isAllowedTpkomUrl('file:///etc/passwd').ok, false);
});

test('isPdfBuffer detects PDF by magic bytes, content-type, or URL extension', () => {
  assert.equal(isPdfBuffer(Buffer.from('%PDF-1.7 test')), true);
  assert.equal(isPdfBuffer(Buffer.from('<html></html>'), 'application/pdf'), true);
  assert.equal(
    isPdfBuffer(Buffer.from('bytes'), 'application/octet-stream', 'https://www.tp-kom.pl/a.pdf'),
    true
  );
  assert.equal(
    isPdfBuffer(Buffer.from('<html></html>'), 'text/html', 'https://www.tp-kom.pl/a.html'),
    false
  );
});

test('bumpVersion increments within same year and resets on new year', () => {
  assert.equal(bumpVersion('2026.1', 2026), '2026.2');
  assert.equal(bumpVersion('2026.9', 2026), '2026.10');
  assert.equal(bumpVersion('2026.3', 2027), '2027.1');
});

test('validateDataset passes on bundled schedule.json', () => {
  const errors = validateDataset(baseSchedule);
  assert.deepEqual(errors, []);
});

test('convertTpkomHtmlToSchedule reproduces 2026 schedule when HTML fixture is present', () => {
  const fixturePath = process.env.TPKOM_HTML_FIXTURE;
  if (!fixturePath || !fs.existsSync(fixturePath)) {
    return;
  }
  const html = fs.readFileSync(fixturePath, 'utf8');
  const result = convertTpkomHtmlToSchedule(html, {
    sourceUrl: baseSchedule.sourceUrl,
    baseSchedule,
  });
  assert.deepEqual(result.validationErrors, []);
  assert.deepEqual(result.warnings, []);
  assert.equal(result.diff.totalDateChanges, 0);
  assert.equal(result.dataset.year, 2026);
  assert.equal(result.dataset.version, '2026.2');
});

test('convertTpkomPdfToSchedule parses 2027 PDF cleanly when PDF fixture is present', async () => {
  const fixturePath = process.env.TPKOM_PDF_FIXTURE;
  if (!fixturePath || !fs.existsSync(fixturePath)) {
    return;
  }
  const pdfBuf = fs.readFileSync(fixturePath);
  const result = await convertTpkomPdfToSchedule(pdfBuf, {
    sourceUrl: 'https://www.tp-kom.pl/test-2027.pdf',
    baseSchedule,
  });
  assert.equal(result.sourceType, 'pdf');
  assert.deepEqual(result.validationErrors, []);
  assert.equal(result.dataset.year, 2027);
  assert.equal(result.dataset.version, '2027.1');
  assert.equal(result.summary.t1Rows, 10);
  assert.equal(result.summary.t2Rows, 10);
  assert.equal(result.summary.t3Rows, 10);
  assert.equal(result.summary.bioDates, 227);
  assert.equal(result.summary.treeDates, 10);
  assert.equal(result.summary.bulkyDates, 20);
});
