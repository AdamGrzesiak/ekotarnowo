const http = require('node:http');
const fs = require('node:fs');
const path = require('node:path');
const { initializeApp, getApps, getApp } = require('firebase-admin/app');
const { getAuth } = require('firebase-admin/auth');
const { getFirestore } = require('firebase-admin/firestore');
const {
  fetchTpkomHtml,
  convertTpkomHtmlToSchedule,
  validateDataset,
  diffSchedules,
} = require('./converter');

const PORT = Number(process.env.PORT || 8080);
const HOST = process.env.K_SERVICE ? '0.0.0.0' : '127.0.0.1';
const ADMIN_EMAIL = (process.env.ADMIN_EMAIL || 'a.grzsk@gmail.com').trim().toLowerCase();

const SCHEDULE_PATH = path.join(__dirname, 'schedule.json');
const INDEX_PATH = path.join(__dirname, 'index.html');
const LOGO_PATH = path.join(__dirname, 'logo.png');
const FIREBASE_CONFIG_PATH = path.join(__dirname, 'firebase-applet-config.json');

const bundledScheduleRaw = fs.readFileSync(SCHEDULE_PATH, 'utf8');
const bundledScheduleObj = JSON.parse(bundledScheduleRaw);
const indexHtml = fs.readFileSync(INDEX_PATH, 'utf8');
const logoBuf = fs.existsSync(LOGO_PATH) ? fs.readFileSync(LOGO_PATH) : null;
const firebaseWebConfig = fs.existsSync(FIREBASE_CONFIG_PATH)
  ? JSON.parse(fs.readFileSync(FIREBASE_CONFIG_PATH, 'utf8'))
  : null;

// Initialize Firebase Admin SDK (Auth uses public certs + projectId; Firestore uses Cloud Run ADC)
let db = null;
let authAdmin = null;
let firebaseInitError = null;
const hasAdcOrCloudRun = Boolean(
  process.env.K_SERVICE ||
    process.env.GOOGLE_APPLICATION_CREDENTIALS ||
    process.env.FIRESTORE_EMULATOR_HOST
);
try {
  const projectId = firebaseWebConfig?.projectId || process.env.GOOGLE_CLOUD_PROJECT;
  const app = getApps().length
    ? getApp()
    : initializeApp(projectId ? { projectId } : {});
  authAdmin = getAuth(app);
  if (hasAdcOrCloudRun) {
    const databaseId = firebaseWebConfig?.firestoreDatabaseId || 'ekotarnowo-db';
    db = getFirestore(app, databaseId);
  }
} catch (err) {
  firebaseInitError = err.message;
  console.warn('Firebase Admin initialization warning:', err.message);
}

// Active schedule state (Firestore-backed with bundled fallback + 60s cache TTL)
let activeScheduleRaw = bundledScheduleRaw;
let activeScheduleObj = bundledScheduleObj;
let activeSource = 'bundled';
let activePublishedBy = null;
let activePublishedAt = null;
let lastFirestoreRefreshMs = 0;
const CACHE_TTL_MS = 60 * 1000;

async function getActiveSchedule(forceRefresh = false) {
  const now = Date.now();
  if (db && (forceRefresh || now - lastFirestoreRefreshMs > CACHE_TTL_MS)) {
    lastFirestoreRefreshMs = now;
    try {
      const snap = await db.collection('schedules').doc('current').get();
      if (snap.exists) {
        const data = snap.data();
        if (data && typeof data.payloadJson === 'string') {
          const parsed = JSON.parse(data.payloadJson);
          if (validateDataset(parsed).length === 0) {
            activeScheduleRaw = data.payloadJson;
            activeScheduleObj = parsed;
            activeSource = 'firestore';
            activePublishedBy = data.publishedBy || null;
            activePublishedAt = data.publishedAt || null;
          }
        }
      }
    } catch (err) {
      console.warn('Firestore refresh fallback to cached schedule:', err.message);
    }
  }
  return {
    raw: activeScheduleRaw,
    obj: activeScheduleObj,
    source: activeSource,
    publishedBy: activePublishedBy,
    publishedAt: activePublishedAt,
  };
}

function sendJson(res, status, payload, extraHeaders = {}) {
  res.writeHead(status, {
    'Content-Type': 'application/json; charset=utf-8',
    'Cache-Control': 'no-store',
    ...extraHeaders,
  });
  res.end(JSON.stringify(payload));
}

function readJsonBody(req, maxBytes = 2 * 1024 * 1024) {
  return new Promise((resolve, reject) => {
    const chunks = [];
    let size = 0;
    req.on('data', (chunk) => {
      size += chunk.length;
      if (size > maxBytes) {
        reject(new Error('Przekroczono maksymalny rozmiar żądania.'));
        req.destroy();
        return;
      }
      chunks.push(chunk);
    });
    req.on('end', () => {
      try {
        const text = Buffer.concat(chunks).toString('utf8');
        resolve(text ? JSON.parse(text) : {});
      } catch {
        reject(new Error('Nieprawidłowy JSON w treści żądania.'));
      }
    });
    req.on('error', reject);
  });
}

async function verifyAdminRequest(req) {
  if (!authAdmin) {
    return { ok: false, status: 503, error: 'Firebase Auth nie jest skonfigurowane na serwerze.' };
  }
  const authHeader = req.headers.authorization || '';
  const match = authHeader.match(/^Bearer\s+(.+)$/i);
  if (!match) {
    return { ok: false, status: 401, error: 'Wymagane zalogowanie kontem administratora.' };
  }
  try {
    const decoded = await authAdmin.verifyIdToken(match[1]);
    const email = (decoded.email || '').trim().toLowerCase();
    if (!decoded.email_verified || email !== ADMIN_EMAIL) {
      return {
        ok: false,
        status: 403,
        error: `Brak uprawnień administratora dla konta ${email || '(nieznane)'}.`,
      };
    }
    return { ok: true, user: { uid: decoded.uid, email } };
  } catch (err) {
    return { ok: false, status: 401, error: 'Nieprawidłowa lub wygasła sesja logowania.' };
  }
}

const server = http.createServer(async (req, res) => {
  const urlPath = (req.url || '/').split('?')[0];

  if (req.method === 'OPTIONS') {
    res.writeHead(204, {
      'Access-Control-Allow-Origin': '*',
      'Access-Control-Allow-Methods': 'GET, POST, HEAD, OPTIONS',
      'Access-Control-Allow-Headers': 'Content-Type, Accept, Authorization',
    });
    res.end();
    return;
  }

  try {
    if ((urlPath === '/schedule.json' || urlPath === '/api/schedule.json') && (req.method === 'GET' || req.method === 'HEAD')) {
      const active = await getActiveSchedule();
      res.writeHead(200, {
        'Content-Type': 'application/json; charset=utf-8',
        'Access-Control-Allow-Origin': '*',
        'Cache-Control': 'public, max-age=60',
      });
      if (req.method === 'HEAD') {
        res.end();
        return;
      }
      res.end(active.raw);
      return;
    }

    if (urlPath === '/api/status' && req.method === 'GET') {
      const active = await getActiveSchedule(true);
      sendJson(res, 200, {
        version: active.obj.version,
        year: active.obj.year,
        updatedAt: active.obj.updatedAt,
        sourceUrl: active.obj.sourceUrl,
        locations: active.obj.locations.length,
        announcements: active.obj.announcements || [],
        storage: active.source,
        publishedBy: active.publishedBy,
        publishedAt: active.publishedAt,
      });
      return;
    }

    if (urlPath === '/api/firebase-config' && req.method === 'GET') {
      if (!firebaseWebConfig) {
        sendJson(res, 503, { error: 'Brak konfiguracji Firebase Web SDK.' });
        return;
      }
      sendJson(res, 200, {
        apiKey: firebaseWebConfig.apiKey,
        authDomain: firebaseWebConfig.authDomain,
        projectId: firebaseWebConfig.projectId,
        appId: firebaseWebConfig.appId,
      });
      return;
    }

    if (urlPath === '/health' && (req.method === 'GET' || req.method === 'HEAD')) {
      const active = await getActiveSchedule();
      sendJson(res, 200, {
        ok: true,
        service: 'ekotarnowo-ota',
        version: active.obj.version,
        year: active.obj.year,
        locations: active.obj.locations.length,
        updatedAt: active.obj.updatedAt,
        storage: active.source,
        firestoreConfigured: Boolean(db),
        firebaseInitError,
      });
      return;
    }

    if (urlPath === '/api/convert' && req.method === 'POST') {
      const authCheck = await verifyAdminRequest(req);
      if (!authCheck.ok) {
        sendJson(res, authCheck.status, { error: authCheck.error });
        return;
      }
      const body = await readJsonBody(req);
      const sourceUrl = String(body.url || '').trim();
      const versionOverride = body.versionOverride ? String(body.versionOverride).trim() : undefined;
      if (!sourceUrl) {
        sendJson(res, 400, { error: 'Podaj link do strony HTML z harmonogramem TP-KOM.' });
        return;
      }
      const active = await getActiveSchedule(true);
      const fetched = await fetchTpkomHtml(sourceUrl);
      const converted = convertTpkomHtmlToSchedule(fetched.html, {
        sourceUrl: fetched.finalUrl,
        baseSchedule: active.obj,
        versionOverride,
      });
      sendJson(res, 200, {
        ok: true,
        fetchedBytes: fetched.bytes,
        finalUrl: fetched.finalUrl,
        ...converted,
      });
      return;
    }

    if (urlPath === '/api/publish' && req.method === 'POST') {
      const authCheck = await verifyAdminRequest(req);
      if (!authCheck.ok) {
        sendJson(res, authCheck.status, { error: authCheck.error });
        return;
      }
      if (!db) {
        sendJson(res, 503, { error: 'Baza Firestore nie jest dostępna na serwerze.' });
        return;
      }
      const body = await readJsonBody(req);
      const dataset = body.dataset;
      if (!dataset || typeof dataset !== 'object') {
        sendJson(res, 400, { error: 'Brak obiektu dataset do publikacji.' });
        return;
      }

      // Optional announcement attached during publish
      if (body.announcement && body.announcement.title && body.announcement.body) {
        const ann = {
          id: `ann-${Date.now()}`,
          title: String(body.announcement.title).trim().slice(0, 120),
          body: String(body.announcement.body).trim().slice(0, 500),
          severity: ['info', 'warning', 'urgent'].includes(body.announcement.severity)
            ? body.announcement.severity
            : 'info',
        };
        if (body.announcement.expiresAt && /^\d{4}-\d{2}-\d{2}/.test(body.announcement.expiresAt)) {
          ann.expiresAt = String(body.announcement.expiresAt).trim();
        }
        dataset.announcements = [ann, ...(Array.isArray(dataset.announcements) ? dataset.announcements : [])];
      } else if (body.clearAnnouncements) {
        dataset.announcements = [];
      }

      const errors = validateDataset(dataset);
      if (errors.length > 0) {
        sendJson(res, 400, { error: 'Walidacja schedule.json nie powiodła się.', validationErrors: errors });
        return;
      }

      const active = await getActiveSchedule(true);
      const diff = diffSchedules(active.obj, dataset);
      const payloadJson = JSON.stringify(dataset, null, 2);
      const publishedAt = new Date().toISOString().replace(/\.\d{3}Z$/, 'Z');

      await db.collection('schedules').doc('current').set({
        schemaVersion: dataset.schemaVersion,
        version: dataset.version,
        year: dataset.year,
        updatedAt: dataset.updatedAt,
        sourceUrl: dataset.sourceUrl,
        publishedBy: authCheck.user.email,
        publishedAt,
        payloadJson,
      });

      const historyId = `${dataset.version.replace(/[^a-zA-Z0-9._-]/g, '_')}_${Date.now()}`;
      await db.collection('schedules_history').doc(historyId).set({
        version: dataset.version,
        year: dataset.year,
        sourceUrl: dataset.sourceUrl,
        publishedBy: authCheck.user.email,
        publishedAt,
        totalDateChanges: diff.totalDateChanges,
      });

      // Immediately update in-memory cache
      activeScheduleRaw = payloadJson;
      activeScheduleObj = dataset;
      activeSource = 'firestore';
      activePublishedBy = authCheck.user.email;
      activePublishedAt = publishedAt;
      lastFirestoreRefreshMs = Date.now();

      sendJson(res, 200, {
        ok: true,
        version: dataset.version,
        year: dataset.year,
        updatedAt: dataset.updatedAt,
        publishedAt,
        publishedBy: authCheck.user.email,
        scheduleUrl: '/schedule.json',
      });
      return;
    }

    if (urlPath === '/logo.png' && logoBuf) {
      res.writeHead(200, {
        'Content-Type': 'image/png',
        'Cache-Control': 'public, max-age=86400',
      });
      res.end(logoBuf);
      return;
    }

    if ((urlPath === '/' || urlPath === '/index.html') && (req.method === 'GET' || req.method === 'HEAD')) {
      res.writeHead(200, {
        'Content-Type': 'text/html; charset=utf-8',
        'Cache-Control': 'no-cache',
      });
      if (req.method === 'HEAD') {
        res.end();
        return;
      }
      res.end(indexHtml);
      return;
    }

    sendJson(res, 404, { error: 'Not found' });
  } catch (err) {
    console.error('Request error:', err);
    sendJson(res, 500, { error: err.message || 'Wewnętrzny błąd serwera.' });
  }
});

server.listen(PORT, HOST, () => {
  console.log(`EkoTarnowo OTA hosting listening on http://${HOST}:${PORT}`);
  getActiveSchedule(true).catch(() => {});
});
