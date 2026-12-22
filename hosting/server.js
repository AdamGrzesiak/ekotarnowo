const http = require('node:http');
const fs = require('node:fs');
const path = require('node:path');

const PORT = Number(process.env.PORT || 8080);
const HOST = process.env.K_SERVICE ? '0.0.0.0' : '127.0.0.1';

const SCHEDULE_PATH = path.join(__dirname, 'schedule.json');
const INDEX_PATH = path.join(__dirname, 'index.html');
const LOGO_PATH = path.join(__dirname, 'logo.png');

const scheduleRaw = fs.readFileSync(SCHEDULE_PATH, 'utf8');
const scheduleMeta = JSON.parse(scheduleRaw);
const indexHtml = fs.readFileSync(INDEX_PATH, 'utf8');
const logoBuf = fs.existsSync(LOGO_PATH) ? fs.readFileSync(LOGO_PATH) : null;

const server = http.createServer((req, res) => {
  const urlPath = (req.url || '/').split('?')[0];

  if (req.method === 'OPTIONS') {
    res.writeHead(204, {
      'Access-Control-Allow-Origin': '*',
      'Access-Control-Allow-Methods': 'GET, HEAD, OPTIONS',
      'Access-Control-Allow-Headers': 'Content-Type, Accept',
    });
    res.end();
    return;
  }

  if (urlPath === '/schedule.json' || urlPath === '/api/schedule.json') {
    res.writeHead(200, {
      'Content-Type': 'application/json; charset=utf-8',
      'Access-Control-Allow-Origin': '*',
      'Cache-Control': 'public, max-age=300',
    });
    if (req.method === 'HEAD') {
      res.end();
      return;
    }
    res.end(scheduleRaw);
    return;
  }

  if (urlPath === '/health') {
    res.writeHead(200, {
      'Content-Type': 'application/json; charset=utf-8',
      'Cache-Control': 'no-store',
    });
    res.end(
      JSON.stringify({
        ok: true,
        service: 'ekotarnowo-ota',
        version: scheduleMeta.version,
        year: scheduleMeta.year,
        locations: scheduleMeta.locations.length,
        updatedAt: scheduleMeta.updatedAt,
      })
    );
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

  if (urlPath === '/' || urlPath === '/index.html') {
    res.writeHead(200, {
      'Content-Type': 'text/html; charset=utf-8',
      'Cache-Control': 'public, max-age=300',
    });
    if (req.method === 'HEAD') {
      res.end();
      return;
    }
    res.end(indexHtml);
    return;
  }

  res.writeHead(404, { 'Content-Type': 'application/json; charset=utf-8' });
  res.end(JSON.stringify({ error: 'Not found' }));
});

server.listen(PORT, HOST, () => {
  console.log(`EkoTarnowo OTA hosting listening on http://localhost:${PORT}`);
});
