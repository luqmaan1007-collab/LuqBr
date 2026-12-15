import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import net from 'node:net';
import { spawn, execFileSync } from 'node:child_process';
import { chromium } from 'playwright';

const PORT = Number(process.env.PORT || 8090);
const TOKEN = process.env.LUQBR_ACCESS_PASSWORD || '';
const NOVNC = '/usr/share/novnc';
const EXT_DIR = path.join(os.homedir(), 'luqbr-extensions');
const PROFILE = path.join(os.homedir(), 'luqbr-profile');
const VNC_PROXY_PORT = 6081;
fs.mkdirSync(EXT_DIR, { recursive: true });
fs.mkdirSync(PROFILE, { recursive: true });
if (TOKEN.length < 16) { console.error('LUQBR_ACCESS_PASSWORD must be at least 16 characters.'); process.exit(1); }

let context = null;
let browserPage = null;
let starting = null;

function authorized(req, url) {
  const h = req.headers.authorization || '';
  const bearer = h.startsWith('Bearer ') ? h.slice(7) : '';
  return bearer === TOKEN || url.searchParams.get('token') === TOKEN;
}
function json(res, code, data) {
  res.writeHead(code, { 'content-type': 'application/json; charset=utf-8', 'cache-control': 'no-store' });
  res.end(JSON.stringify(data));
}
function safeName(s) { return String(s || '').replace(/[^a-zA-Z0-9._-]/g, '_').slice(0, 100) || 'extension'; }
function findManifest(dir, depth = 4) {
  if (fs.existsSync(path.join(dir, 'manifest.json'))) return dir;
  if (!depth) return null;
  for (const ent of fs.readdirSync(dir, { withFileTypes: true })) {
    if (ent.isDirectory()) { const found = findManifest(path.join(dir, ent.name), depth - 1); if (found) return found; }
  }
  return null;
}
function extensions() {
  return fs.readdirSync(EXT_DIR, { withFileTypes: true }).filter(x => x.isDirectory()).flatMap(ent => {
    const dir = path.join(EXT_DIR, ent.name);
    try { const m = JSON.parse(fs.readFileSync(path.join(dir, 'manifest.json'), 'utf8')); return [{ id: ent.name, name: m.name || ent.name, version: m.version || '', manifest_version: m.manifest_version || 2 }]; }
    catch { return []; }
  });
}
async function launchBrowser() {
  if (starting) return starting;
  starting = (async () => {
    if (context) { await context.close().catch(() => {}); context = null; }
    const dirs = extensions().map(x => path.join(EXT_DIR, x.id));
    const args = ['--no-sandbox', '--disable-dev-shm-usage', '--no-first-run', '--no-default-browser-check'];
    if (dirs.length) args.push('--disable-extensions-except=' + dirs.join(','), '--load-extension=' + dirs.join(','));
    context = await chromium.launchPersistentContext(PROFILE, {
      headless: false, executablePath: chromium.executablePath(),
      viewport: { width: 1365, height: 850 }, args
    });
    const pages = context.pages();
    browserPage = pages[0] || await context.newPage();
    if (!browserPage.url() || browserPage.url() === 'about:blank') await browserPage.goto('https://www.google.com', { waitUntil: 'domcontentloaded' });
  })();
  try { await starting; } finally { starting = null; }
}
async function readBody(req, max = 250 * 1024 * 1024) {
  const chunks = []; let size = 0;
  for await (const chunk of req) { size += chunk.length; if (size > max) throw new Error('Upload exceeds 250 MB limit'); chunks.push(chunk); }
  return Buffer.concat(chunks);
}
function sendFile(res, pathname) {
  const clean = decodeURIComponent(pathname).replace(/^\/+/, '');
  const target = path.resolve(NOVNC, clean || 'vnc.html');
  if (!target.startsWith(path.resolve(NOVNC) + path.sep) || !fs.existsSync(target) || !fs.statSync(target).isFile()) { res.writeHead(404); res.end('Not found'); return; }
  const types = { '.html':'text/html', '.js':'text/javascript', '.css':'text/css', '.png':'image/png', '.svg':'image/svg+xml', '.woff':'font/woff', '.woff2':'font/woff2', '.json':'application/json' };
  res.writeHead(200, { 'content-type': types[path.extname(target)] || 'application/octet-stream', 'cache-control':'no-store' });
  fs.createReadStream(target).pipe(res);
}

const server = http.createServer(async (req, res) => {
  const url = new URL(req.url, 'http://localhost');
  try {
    if (url.pathname.startsWith('/api/')) {
      if (!authorized(req, url)) return json(res, 401, { error: 'Unauthorized' });
      if (req.method === 'GET' && url.pathname === '/api/state') return json(res, 200, { running: !!context, extensions: extensions(), browser: 'Chromium via Playwright', maxSessionHours: 6 });
      if (req.method === 'POST' && url.pathname === '/api/extensions/zip') {
        const data = await readBody(req), tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'luqbr-zip-'));
        try {
          const zip = path.join(tmp, 'extension.zip'), out = path.join(tmp, 'out');
          fs.writeFileSync(zip, data); fs.mkdirSync(out); execFileSync('unzip', ['-q', '-o', zip, '-d', out]);
          const root = findManifest(out); if (!root) throw new Error('ZIP does not contain manifest.json');
          const manifest = JSON.parse(fs.readFileSync(path.join(root, 'manifest.json'), 'utf8'));
          const dest = path.join(EXT_DIR, safeName(manifest.name));
          fs.rmSync(dest, { recursive: true, force: true }); fs.cpSync(root, dest, { recursive: true });
        } finally { fs.rmSync(tmp, { recursive: true, force: true }); }
        return json(res, 200, { ok: true, extensions: extensions(), restartRequired: true });
      }
      if (req.method === 'POST' && url.pathname === '/api/extensions/file') {
        const rel = url.searchParams.get('path') || '', parts = rel.split('/').filter(Boolean);
        if (!parts.length || parts.some(p => p === '.' || p === '..')) return json(res, 400, { error: 'Invalid extension path' });
        const base = safeName(parts.shift()), dest = path.join(EXT_DIR, base, ...parts.map(safeName));
        const data = await readBody(req); fs.mkdirSync(path.dirname(dest), { recursive: true }); fs.writeFileSync(dest, data);
        return json(res, 200, { ok: true });
      }
      if (req.method === 'POST' && url.pathname === '/api/extensions/reload') {
        if (!extensions().length) return json(res, 400, { error: 'No valid extension manifests found' });
        await launchBrowser(); return json(res, 200, { ok: true, extensions: extensions() });
      }
      if (req.method === 'POST' && url.pathname === '/api/navigate') {
        const body = JSON.parse((await readBody(req, 1024 * 1024)).toString('utf8') || '{}');
        if (!body.url || !/^https?:\/\//i.test(body.url)) return json(res, 400, { error: 'Use an http:// or https:// URL' });
        if (!context) await launchBrowser();
        browserPage = context.pages()[0] || await context.newPage();
        await browserPage.goto(body.url, { waitUntil: 'domcontentloaded' });
        return json(res, 200, { ok: true, url: browserPage.url() });
      }
      return json(res, 404, { error: 'Unknown API route' });
    }
    if (url.pathname === '/health') return json(res, 200, { ok: true, service: 'LuqBr remote Chromium' });
    return sendFile(res, url.pathname);
  } catch (e) { console.error(e); return json(res, 400, { error: e.message || 'Runtime error' }); }
});

server.on('upgrade', (req, socket, head) => {
  const url = new URL(req.url, 'http://localhost');
  if (url.pathname !== '/websockify' || url.searchParams.get('token') !== TOKEN) {
    socket.write('HTTP/1.1 401 Unauthorized\r\nConnection: close\r\n\r\n'); socket.destroy(); return;
  }
  const upstream = net.connect(VNC_PROXY_PORT, '127.0.0.1');
  upstream.on('connect', () => {
    const lines = ['GET ' + req.url + ' HTTP/1.1', ...Object.entries(req.headers).map(([k,v]) => k + ': ' + v), '', ''];
    upstream.write(lines.join('\r\n')); if (head && head.length) upstream.write(head);
    socket.pipe(upstream); upstream.pipe(socket);
  });
  upstream.on('error', () => socket.destroy()); socket.on('error', () => upstream.destroy());
});

await launchBrowser();
server.listen(PORT, '0.0.0.0', () => console.log('LuqBr runtime listening on ' + PORT));
process.on('SIGTERM', async () => { if (context) await context.close().catch(() => {}); server.close(() => process.exit(0)); });
