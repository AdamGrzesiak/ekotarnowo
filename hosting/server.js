const http = require('node:http');
const fs = require('node:fs');
const path = require('node:path');
const { initializeApp, getApps, getApp, cert } = require('firebase-admin/app');
const { getAuth } = require('firebase-admin/auth');
const { getFirestore } = require('firebase-admin/firestore');
const { getMessaging } = require('firebase-admin/messaging');
const {
  isPdfBuffer,
  fetchTpkomDocument,
  convertTpkomHtmlToSchedule,
  convertTpkomPdfToSchedule,
  validateDataset,
  bumpVersion,
  diffSchedules,
} = require('./converter');

const PORT = Number(process.env.PORT || 8080);
const HOST = process.env.K_SERVICE ? '0.0.0.0' : '127.0.0.1';
const ADMIN_EMAIL = (process.env.ADMIN_EMAIL || 'a.grzsk@gmail.com').trim().toLowerCase();
const FCM_ANNOUNCEMENTS_TOPIC = 'tpkom_announcements';

const SCHEDULE_PATH = path.join(__dirname, 'schedule.json');
const INDEX_PATH = path.join(__dirname, 'index.html');
const PRIVACY_PATH = path.join(__dirname, 'privacy.html');
const LOGO_PATH = path.join(__dirname, 'logo.png');
const FIREBASE_CONFIG_PATH = path.join(__dirname, 'firebase-applet-config.json');

const bundledScheduleRaw = fs.readFileSync(SCHEDULE_PATH, 'utf8');
const bundledScheduleObj = JSON.parse(bundledScheduleRaw);
const indexHtml = fs.readFileSync(INDEX_PATH, 'utf8');
const privacyHtml = fs.existsSync(PRIVACY_PATH) ? fs.readFileSync(PRIVACY_PATH, 'utf8') : null;
const logoBuf = fs.existsSync(LOGO_PATH) ? fs.readFileSync(LOGO_PATH) : null;
const firebaseWebConfig = fs.existsSync(FIREBASE_CONFIG_PATH)
  ? JSON.parse(fs.readFileSync(FIREBASE_CONFIG_PATH, 'utf8'))
  : null;

// Initialize Firebase Admin SDK (Auth uses public certs + projectId; Firestore uses Cloud Run ADC)
let db = null;
let authAdmin = null;
let messagingAdmin = null;
let fcmProjectId = null;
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
    messagingAdmin = getMessaging(app);
    fcmProjectId = projectId || null;
  }
} catch (err) {
  firebaseInitError = err.message;
  console.warn('Firebase Admin initialization warning:', err.message);
}

// Optional dedicated free Firebase Spark project for FCM pushes (via FCM_SERVICE_ACCOUNT_JSON)
if (process.env.FCM_SERVICE_ACCOUNT_JSON) {
  try {
    const rawVal = process.env.FCM_SERVICE_ACCOUNT_JSON.trim();
    const jsonStr = rawVal.startsWith('{')
      ? rawVal
      : Buffer.from(rawVal, 'base64').toString('utf8');
    const sa = JSON.parse(jsonStr);
    const fcmApp = initializeApp(
      { credential: cert(sa), projectId: sa.project_id },
      'fcm-push'
    );
    messagingAdmin = getMessaging(fcmApp);
    fcmProjectId = sa.project_id || null;
    console.log('Dedicated FCM push project initialized:', fcmProjectId);
  } catch (err) {
    console.warn('Dedicated FCM_SERVICE_ACCOUNT_JSON init error:', err.message);
  }
}

const FCM_LOCATION_TOPIC_PREFIX = 'tpkom_loc_';

function sanitizeTargetLocationIds(rawIds, dataset) {
  if (!Array.isArray(rawIds) || rawIds.length === 0) return [];
  const validSet = new Set((dataset?.locations || []).map((l) => l.id));
  const unique = [];
  for (const raw of rawIds) {
    const id = String(raw || '').trim();
    if (id && validSet.has(id) && !unique.includes(id)) {
      unique.push(id);
    }
  }
  // Selecting every single location is equivalent to broadcasting to everyone
  if (validSet.size > 0 && unique.length >= validSet.size) {
    return [];
  }
  return unique;
}

async function sendAnnouncementPush(ann) {
  if (!messagingAdmin || !ann) {
    return { sent: false, error: 'FCM nie jest skonfigurowane.' };
  }
  try {
    const isUrgent = ann.severity === 'urgent';
    const isWarn = ann.severity === 'warning';
    const prefix = isUrgent
      ? 'Pilny komunikat TP-KOM'
      : isWarn
        ? 'Uwaga · TP-KOM'
        : 'Komunikat TP-KOM';
    const color = isUrgent ? '#DC2626' : isWarn ? '#EAB308' : '#2563EB';
    const notifTitle = ann.title ? `${prefix}: ${ann.title}` : prefix;
    const targetIds = Array.isArray(ann.targetLocationIds) ? ann.targetLocationIds : [];

    const basePayload = {
      notification: {
        title: notifTitle,
        body: ann.body,
      },
      data: {
        type: 'announcement',
        announcementId: String(ann.id || ''),
        title: String(ann.title || ''),
        body: String(ann.body || ''),
        severity: String(ann.severity || 'info'),
        targetLocationIds: targetIds.join(','),
      },
      android: {
        priority: 'high',
        notification: {
          channelId: 'ekotarnowo_announcements_v2',
          icon: 'ic_stat_ekotarnowo',
          color,
          sound: 'default',
          priority: 'max',
          visibility: 'public',
        },
      },
      apns: {
        payload: {
          aps: {
            sound: 'default',
          },
        },
      },
    };

    if (targetIds.length === 0) {
      const messageId = await messagingAdmin.send({
        topic: FCM_ANNOUNCEMENTS_TOPIC,
        ...basePayload,
      });
      return { sent: true, messageId, scope: 'all' };
    }

    const topics = targetIds
      .map((id) => `${FCM_LOCATION_TOPIC_PREFIX}${id.replace(/[^a-zA-Z0-9-_.~%]/g, '_')}`);

    if (topics.length === 1) {
      const messageId = await messagingAdmin.send({
        topic: topics[0],
        ...basePayload,
      });
      return { sent: true, messageId, scope: 'regions', targetCount: 1 };
    }

    // FCM condition supports up to 5 topics per expression
    const messageIds = [];
    for (let i = 0; i < topics.length; i += 5) {
      const chunk = topics.slice(i, i + 5);
      const condition = chunk.map((t) => `'${t}' in topics`).join(' || ');
      const messageId = await messagingAdmin.send({
        condition,
        ...basePayload,
      });
      messageIds.push(messageId);
    }
    return { sent: true, messageId: messageIds[0], messageIds, scope: 'regions', targetCount: topics.length };
  } catch (err) {
    console.warn('FCM push send warning:', err.message);
    return { sent: false, error: err.message };
  }
}

// Active schedule state (Firestore-backed with bundled fallback + 60s cache TTL)
let activeScheduleRaw = bundledScheduleRaw;
let activeScheduleObj = bundledScheduleObj;
let activeSource = 'bundled';
let activePublishedBy = null;
let activePublishedAt = null;
let lastFirestoreRefreshMs = 0;
let inFlightFirestoreRefresh = null;
const CACHE_TTL_MS = 60 * 1000;
const ERROR_RETRY_BACKOFF_MS = 5 * 1000;

async function _refreshScheduleFromFirestore() {
  try {
    const ref = db.collection('schedules').doc('current');
    const snap = await ref.get();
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
    } else {
      // Auto-seed Firestore with the initial schedule.json so hosted JSON is always live in Firestore
      const publishedAt = new Date().toISOString().replace(/\.\d{3}Z$/, 'Z');
      await ref.set({
        schemaVersion: bundledScheduleObj.schemaVersion,
        version: bundledScheduleObj.version,
        year: bundledScheduleObj.year,
        updatedAt: bundledScheduleObj.updatedAt,
        sourceUrl: bundledScheduleObj.sourceUrl,
        publishedBy: 'system (inicjalizacja)',
        publishedAt,
        payloadJson: bundledScheduleRaw,
      });
      activeScheduleRaw = bundledScheduleRaw;
      activeScheduleObj = bundledScheduleObj;
      activeSource = 'firestore';
      activePublishedBy = 'system (inicjalizacja)';
      activePublishedAt = publishedAt;
    }
    lastFirestoreRefreshMs = Date.now();
  } catch (err) {
    console.warn('Firestore refresh fallback to cached schedule:', err.message);
    lastFirestoreRefreshMs = Date.now() - CACHE_TTL_MS + ERROR_RETRY_BACKOFF_MS;
  }
}

async function getActiveSchedule(forceRefresh = false) {
  const now = Date.now();
  const needsRefresh =
    db &&
    (forceRefresh ||
      activeSource !== 'firestore' ||
      now - lastFirestoreRefreshMs > CACHE_TTL_MS);

  if (needsRefresh) {
    if (!inFlightFirestoreRefresh) {
      inFlightFirestoreRefresh = _refreshScheduleFromFirestore().finally(() => {
        inFlightFirestoreRefresh = null;
      });
    }
    await inFlightFirestoreRefresh;
  }
  return {
    raw: activeScheduleRaw,
    obj: activeScheduleObj,
    source: activeSource,
    publishedBy: activePublishedBy,
    publishedAt: activePublishedAt,
  };
}

async function persistSchedule(dataset, adminEmail, note = 'schedule_publish', totalDateChanges = 0) {
  if (!db) {
    throw new Error('Baza Firestore nie jest dostępna na serwerze.');
  }
  const errors = validateDataset(dataset);
  if (errors.length > 0) {
    const err = new Error('Walidacja schedule.json nie powiodła się.');
    err.validationErrors = errors;
    err.statusCode = 400;
    throw err;
  }

  const payloadJson = JSON.stringify(dataset, null, 2);
  const publishedAt = new Date().toISOString().replace(/\.\d{3}Z$/, 'Z');

  await db.collection('schedules').doc('current').set({
    schemaVersion: dataset.schemaVersion,
    version: dataset.version,
    year: dataset.year,
    updatedAt: dataset.updatedAt,
    sourceUrl: dataset.sourceUrl,
    publishedBy: adminEmail,
    publishedAt,
    payloadJson,
  });

  const historyId = `${dataset.version.replace(/[^a-zA-Z0-9._-]/g, '_')}_${Date.now()}`;
  await db.collection('schedules_history').doc(historyId).set({
    version: dataset.version,
    year: dataset.year,
    sourceUrl: dataset.sourceUrl,
    publishedBy: adminEmail,
    publishedAt,
    totalDateChanges,
    action: note,
  });

  activeScheduleRaw = payloadJson;
  activeScheduleObj = dataset;
  activeSource = 'firestore';
  activePublishedBy = adminEmail;
  activePublishedAt = publishedAt;
  lastFirestoreRefreshMs = Date.now();

  return { publishedAt };
}

async function getPublishHistory(limit = 20) {
  if (!db) return [];
  try {
    const snap = await db
      .collection('schedules_history')
      .orderBy('publishedAt', 'desc')
      .limit(limit)
      .get();
    return snap.docs.map((doc) => ({ id: doc.id, ...doc.data() }));
  } catch (err) {
    console.warn('History fetch warning:', err.message);
    return [];
  }
}

const SECURITY_HEADERS = {
  'X-Content-Type-Options': 'nosniff',
  'X-Frame-Options': 'DENY',
  'Referrer-Policy': 'same-origin',
};

function sendJson(res, status, payload, extraHeaders = {}) {
  res.writeHead(status, {
    'Content-Type': 'application/json; charset=utf-8',
    'Cache-Control': 'no-store',
    ...SECURITY_HEADERS,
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
  } catch {
    return { ok: false, status: 401, error: 'Nieprawidłowa lub wygasła sesja logowania.' };
  }
}

const server = http.createServer(async (req, res) => {
  const urlPath = (req.url || '/').split('?')[0];

  if (req.method === 'OPTIONS') {
    if (urlPath === '/schedule.json' || urlPath === '/api/schedule.json') {
      res.writeHead(204, {
        'Access-Control-Allow-Origin': '*',
        'Access-Control-Allow-Methods': 'GET, HEAD, OPTIONS',
        'Access-Control-Allow-Headers': 'Content-Type, Accept',
      });
      res.end();
      return;
    }
    res.writeHead(204, SECURITY_HEADERS);
    res.end();
    return;
  }

  try {
    // Public OTA endpoint for the Flutter mobile app
    if (
      (urlPath === '/schedule.json' || urlPath === '/api/schedule.json') &&
      (req.method === 'GET' || req.method === 'HEAD')
    ) {
      const active = await getActiveSchedule();
      res.writeHead(200, {
        'Content-Type': 'application/json; charset=utf-8',
        'Access-Control-Allow-Origin': '*',
        'Cache-Control': 'no-cache, must-revalidate',
        'X-Content-Type-Options': 'nosniff',
      });
      if (req.method === 'HEAD') {
        res.end();
        return;
      }
      res.end(active.raw);
      return;
    }

    // Public Firebase Web SDK config (non-secret client config required for login gate)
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

    // Minimal healthcheck
    if (urlPath === '/health' && (req.method === 'GET' || req.method === 'HEAD')) {
      const active = await getActiveSchedule();
      sendJson(res, 200, {
        ok: true,
        service: 'ekotarnowo-ota',
        version: active.obj.version,
        storage: active.source,
        firestoreConfigured: Boolean(db),
      });
      return;
    }

    // Admin-only full dashboard state
    if (urlPath === '/api/admin/dashboard' && req.method === 'GET') {
      const authCheck = await verifyAdminRequest(req);
      if (!authCheck.ok) {
        sendJson(res, authCheck.status, { error: authCheck.error });
        return;
      }
      const active = await getActiveSchedule(true);
      const history = await getPublishHistory(20);
      sendJson(res, 200, {
        ok: true,
        adminEmail: authCheck.user.email,
        storage: active.source,
        publishedBy: active.publishedBy,
        publishedAt: active.publishedAt,
        fcmConfigured: Boolean(messagingAdmin),
        fcmProject: fcmProjectId,
        firebaseInitError,
        dataset: active.obj,
        history,
      });
      return;
    }

    // Admin-only PDF / HTML -> JSON converter (URL or uploaded file)
    if (urlPath === '/api/convert' && req.method === 'POST') {
      const authCheck = await verifyAdminRequest(req);
      if (!authCheck.ok) {
        sendJson(res, authCheck.status, { error: authCheck.error });
        return;
      }
      const body = await readJsonBody(req, 28 * 1024 * 1024);
      const sourceUrl = String(body.url || '').trim();
      const fileBase64 = typeof body.fileBase64 === 'string' ? body.fileBase64.trim() : '';
      const fileName = String(body.fileName || '').trim();
      const versionOverride = body.versionOverride ? String(body.versionOverride).trim() : undefined;

      if (!fileBase64 && !sourceUrl) {
        sendJson(res, 400, {
          error: 'Wgraj plik PDF/HTML z dysku lub podaj link z domeny tp-kom.pl.',
        });
        return;
      }

      const active = await getActiveSchedule(true);
      let kind;
      let buffer;
      let html = null;
      let finalUrl = sourceUrl || active.obj.sourceUrl;
      let bytes = 0;

      if (fileBase64) {
        const cleanB64 = fileBase64.includes(',') ? fileBase64.split(',').pop() : fileBase64;
        buffer = Buffer.from(cleanB64, 'base64');
        bytes = buffer.length;
        if (bytes < 500) {
          sendJson(res, 400, { error: 'Wgrany plik jest pusty lub uszkodzony.' });
          return;
        }
        if (bytes > 20 * 1024 * 1024) {
          sendJson(res, 400, { error: 'Wgrany plik przekracza limit 20 MB.' });
          return;
        }
        kind = isPdfBuffer(buffer, '', fileName) ? 'pdf' : 'html';
        if (kind === 'html') {
          html = buffer.toString('utf8');
        }
      } else {
        const fetched = await fetchTpkomDocument(sourceUrl);
        kind = fetched.kind;
        buffer = fetched.buffer;
        html = fetched.html;
        finalUrl = fetched.finalUrl;
        bytes = fetched.bytes;
      }

      const converted =
        kind === 'pdf'
          ? await convertTpkomPdfToSchedule(buffer, {
              sourceUrl: finalUrl,
              baseSchedule: active.obj,
              versionOverride,
            })
          : convertTpkomHtmlToSchedule(html, {
              sourceUrl: finalUrl,
              baseSchedule: active.obj,
              versionOverride,
            });
      sendJson(res, 200, {
        ok: true,
        sourceType: kind,
        fetchedBytes: bytes,
        finalUrl,
        ...converted,
      });
      return;
    }

    // Admin-only schedule publisher
    if (urlPath === '/api/publish' && req.method === 'POST') {
      const authCheck = await verifyAdminRequest(req);
      if (!authCheck.ok) {
        sendJson(res, authCheck.status, { error: authCheck.error });
        return;
      }
      const body = await readJsonBody(req);
      const dataset = body.dataset;
      if (!dataset || typeof dataset !== 'object') {
        sendJson(res, 400, { error: 'Brak obiektu dataset do publikacji.' });
        return;
      }

      const active = await getActiveSchedule(true);
      const currentAnnouncements = Array.isArray(active.obj.announcements)
        ? active.obj.announcements
        : [];

      let publishedAnn = null;
      if (body.announcement && body.announcement.title && body.announcement.body) {
        const targetLocationIds = sanitizeTargetLocationIds(body.announcement.targetLocationIds, dataset);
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
        if (targetLocationIds.length > 0) {
          ann.targetLocationIds = targetLocationIds;
        }
        publishedAnn = ann;
        dataset.announcements = [ann, ...currentAnnouncements];
      } else if (body.clearAnnouncements) {
        dataset.announcements = [];
      } else {
        dataset.announcements = currentAnnouncements;
      }

      const diff = diffSchedules(active.obj, dataset);
      const { publishedAt } = await persistSchedule(
        dataset,
        authCheck.user.email,
        'schedule_publish',
        diff.totalDateChanges
      );

      const pushResult = publishedAnn ? await sendAnnouncementPush(publishedAnn) : { sent: false };

      sendJson(res, 200, {
        ok: true,
        version: dataset.version,
        year: dataset.year,
        updatedAt: dataset.updatedAt,
        publishedAt,
        publishedBy: authCheck.user.email,
        scheduleUrl: '/schedule.json',
        pushSent: pushResult.sent,
        pushError: publishedAnn && !pushResult.sent ? (pushResult.error || null) : null,
      });
      return;
    }

    // Admin-only: add announcement directly and broadcast instant FCM push
    if (urlPath === '/api/announcements' && req.method === 'POST') {
      const authCheck = await verifyAdminRequest(req);
      if (!authCheck.ok) {
        sendJson(res, authCheck.status, { error: authCheck.error });
        return;
      }
      const body = await readJsonBody(req);
      const title = String(body.title || '').trim().slice(0, 120);
      const text = String(body.body || '').trim().slice(0, 500);
      if (!title || !text) {
        sendJson(res, 400, { error: 'Podaj tytuł oraz treść komunikatu.' });
        return;
      }
      const active = await getActiveSchedule(true);
      const targetLocationIds = sanitizeTargetLocationIds(body.targetLocationIds, active.obj);
      if (body.targetScope === 'selected' && targetLocationIds.length === 0 && Array.isArray(body.targetLocationIds) && body.targetLocationIds.length === 0) {
        sendJson(res, 400, { error: 'Wybierz co najmniej jeden rejon lub ustaw wysyłkę do wszystkich mieszkańców.' });
        return;
      }

      const severity = ['info', 'warning', 'urgent'].includes(body.severity) ? body.severity : 'info';
      const ann = { id: `ann-${Date.now()}`, title, body: text, severity };
      if (body.expiresAt && /^\d{4}-\d{2}-\d{2}/.test(String(body.expiresAt).trim())) {
        ann.expiresAt = String(body.expiresAt).trim();
      }
      if (targetLocationIds.length > 0) {
        ann.targetLocationIds = targetLocationIds;
      }

      const nextDataset = JSON.parse(JSON.stringify(active.obj));
      nextDataset.updatedAt = new Date().toISOString().replace(/\.\d{3}Z$/, 'Z');
      nextDataset.announcements = [ann, ...(Array.isArray(nextDataset.announcements) ? nextDataset.announcements : [])];

      const { publishedAt } = await persistSchedule(nextDataset, authCheck.user.email, 'announcement_added', 0);
      const pushResult = await sendAnnouncementPush(ann);

      sendJson(res, 200, {
        ok: true,
        announcement: ann,
        version: nextDataset.version,
        publishedAt,
        pushSent: pushResult.sent,
        pushError: pushResult.sent ? null : pushResult.error,
      });
      return;
    }

    // Admin-only: delete announcement by ID (keeps schedule version unchanged)
    if (urlPath.startsWith('/api/announcements/') && req.method === 'DELETE') {
      const authCheck = await verifyAdminRequest(req);
      if (!authCheck.ok) {
        sendJson(res, authCheck.status, { error: authCheck.error });
        return;
      }
      const annId = decodeURIComponent(urlPath.slice('/api/announcements/'.length));
      const active = await getActiveSchedule(true);
      const currentAnns = Array.isArray(active.obj.announcements) ? active.obj.announcements : [];
      const filtered = currentAnns.filter((a) => a.id !== annId);
      if (filtered.length === currentAnns.length) {
        sendJson(res, 404, { error: 'Nie znaleziono komunikatu o podanym ID.' });
        return;
      }
      const nextDataset = JSON.parse(JSON.stringify(active.obj));
      nextDataset.updatedAt = new Date().toISOString().replace(/\.\d{3}Z$/, 'Z');
      nextDataset.announcements = filtered;

      const { publishedAt } = await persistSchedule(nextDataset, authCheck.user.email, 'announcement_removed', 0);
      sendJson(res, 200, { ok: true, version: nextDataset.version, publishedAt });
      return;
    }

    if (urlPath === '/logo.png' && logoBuf) {
      res.writeHead(200, {
        'Content-Type': 'image/png',
        'Cache-Control': 'public, max-age=86400',
        'X-Content-Type-Options': 'nosniff',
      });
      res.end(logoBuf);
      return;
    }

    if (
      (urlPath === '/privacy' ||
        urlPath === '/privacy.html' ||
        urlPath === '/polityka-prywatnosci') &&
      privacyHtml &&
      (req.method === 'GET' || req.method === 'HEAD')
    ) {
      res.writeHead(200, {
        'Content-Type': 'text/html; charset=utf-8',
        'Cache-Control': 'public, max-age=3600',
        ...SECURITY_HEADERS,
      });
      if (req.method === 'HEAD') {
        res.end();
        return;
      }
      res.end(privacyHtml);
      return;
    }

    if ((urlPath === '/' || urlPath === '/index.html') && (req.method === 'GET' || req.method === 'HEAD')) {
      res.writeHead(200, {
        'Content-Type': 'text/html; charset=utf-8',
        'Cache-Control': 'no-cache',
        ...SECURITY_HEADERS,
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
    const status = err.statusCode || 500;
    sendJson(res, status, {
      error: err.message || 'Wewnętrzny błąd serwera.',
      validationErrors: err.validationErrors,
    });
  }
});

server.listen(PORT, HOST, () => {
  console.log(`EkoTarnowo Admin Portal & OTA listening on http://${HOST}:${PORT}`);
  getActiveSchedule(true).catch(() => {});
});
