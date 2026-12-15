import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import net from 'node:net';
import { spawn } from 'node:child_process';
import { chromium } from 'playwright';

const PORT = Number(process.env.PORT || 8090);
const TOKEN = process.env.LUQBR_ACCESS_PASSWORD || '';
const NOVNC = '/usr/share/novnc';
const EXT_DIR = path.join(os.homedir(), 'luqbr-extensions');
const PROFILE = path.join(os.homedir(), 'luqbr-profile');
const VNC_PROXY_PORT = 6081;
const MAX_UPLOAD = 250 * 1024 * 1024;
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
  res.writeHead(code, { 'content-type': 'application/json; charset=utf-8', 'cache-control': 'no-store', 'access-control-allow-origin': '*' });
  res.end(JSON.stringify(data));
}
function safeName(s) { return String(s || '').replace(/[^a-zA-Z0-9._-]/g, '_').slice(0, 100) || 'extension'; }
function validManifest(dir) {
  const file = path.join(dir, 'manifest.json');
  if (!fs.existsSync(file) || !fs.statSync(file).isFile()) return null;
  let m;
  try { m = JSON.parse(fs.readFileSync(file, 'utf8')); } catch { return null; }
  if (![2, 3].includes(Number(m.manifest_version)) || !m.name || !m.version) return null;
  const missing = [];
  const check = (p) => {
    if (typeof p === 'string' && !fs.existsSync(path.resolve(dir, p))) missing.push(p);
  };
  for (const cs of (m.content_scripts || [])) {
    for (const p of [...(cs.js || []), ...(cs.css || [])]) check(p);
  }
  if (m.background?.service_worker) check(m.background.service_worker);
  for (const p of (m.background?.scripts || [])) check(p);
  if (m.action?.default_popup) check(m.action.default_popup);
  if (m.browser_action?.default_popup) check(m.browser_action.default_popup);
  return { manifest: m, missing };
}
function extensions() {
  return fs.readdirSync(EXT_DIR, { withFileTypes: true }).filter(x => x.isDirectory()).flatMap(ent => {
    const dir = path.join(EXT_DIR, ent.name), parsed = validManifest(dir);
    if (!parsed) return [];
    const m = parsed.manifest;
    const matches = (m.content_scripts || []).flatMap(x => x.matches || []);
    return [{
      id: ent.name, name: m.name, version: m.version,
      manifest_version: Number(m.manifest_version),
      description: m.description || '',
      permissions: m.permissions || [],
      host_permissions: m.host_permissions || [],
      content_script_matches: [...new Set(matches)],
      content_scripts: (m.content_scripts || []).length,
      background: m.background || null,
      missing_files: parsed.missing,
      enabled: parsed.missing.length === 0
    }];
  });
}
function findManifest(dir, depth = 5) {
  if (fs.existsSync(path.join(dir, 'manifest.json'))) return dir;
  if (!depth) return null;
  for (const ent of fs.readdirSync(dir, { withFileTypes: true })) {
    if (ent.isDirectory() && !ent.isSymbolicLink()) {
      const found = findManifest(path.join(dir, ent.name), depth - 1);
      if (found) return found;
    }
  }
  return null;
}
async function launchBrowser() {
  if (starting) return starting;
  starting = (async () => {
    const previousUrl = browserPage?.url();
    if (context) { await context.close().catch(() => {}); context = null; }
    const dirs = extensions().filter(x => x.enabled).map(x => path.join(EXT_DIR, x.id));
    const args = ['--no-sandbox', '--disable-dev-shm-usage', '--no-first-run', '--no-default-browser-check'];
    if (dirs.length) args.push('--disable-extensions-except=' + dirs.join(','), '--load-extension=' + dirs.join(','));
    context = await chromium.launchPersistentContext(PROFILE, {
      channel: 'chromium',
      headless: false,
      viewport: { width: 1365, height: 850 },
      args,
      ignoreDefaultArgs: ['--disable-extensions']
    });
    const pages = context.pages();
    browserPage = pages[0] || await context.newPage();
    if (previousUrl && /^https?:\\/\\//i.test(previousUrl)) {
      await browserPage.goto(previousUrl, { waitUntil: 'domcontentloaded' }).catch(() => {});
    } else if (!browserPage.url() || browserPage.url() === 'about:blank') {
      await browserPage.goto('https://www.google.com', { waitUntil: 'domcontentloaded' });
    }
  })();
  try { await starting; } finally { starting = null; }
}
async function readBody(req, max = MAX_UPLOAD) {
  const chunks = []; let size = 0;
  for await (const chunk of req) {
    size += chunk.length;
    if (size > max) throw new Error('Upload exceeds 250 MB limit');
    chunks.push(chunk);
  }
  return Buffer.concat(chunks);
}
function sendFile(res, pathname) {
  let clean;
  try { clean = decodeURIComponent(pathname).replace(/^\/+/, ''); } catch { res.writeHead(400); res.end('Bad path'); return; }
  const target = path.resolve(NOVNC, clean || 'vnc.html');
  if (!target.startsWith(path.resolve(NOVNC) + path.sep) || !fs.existsSync(target) || !fs.statSync(target).isFile()) {
    res.writeHead(404); res.end('Not found'); return;
  }
  const types = { '.html':'text/html', '.js':'text/javascript', '.css':'text/css', '.png':'image/png', '.svg':'image/svg+xml', '.woff':'font/woff', '.woff2':'font/woff2', '.json':'application/json' };
  res.writeHead(200, { 'content-type': types[path.extname(target)] || 'application/octet-stream', 'cache-control':'no-store' });
  fs.createReadStream(target).pipe(res);
}
function installZip(data) {
  const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'luqbr-zip-'));
  try {
    const zip = path.join(tmp, 'extension.zip'), out = path.join(tmp, 'out');
    fs.writeFileSync(zip, data); fs.mkdirSync(out);
    const entries = (awaitlessExec(zip) || '').split('\n').filter(Boolean);
    for (const entry of entries) {
      const normalized = entry.replace(/\\/g, '/');
      if (normalized.startsWith('/') || /^[A-Za-z]:/.test(normalized) || normalized.split('/').some(p => p === '..')) {
        throw new Error('Unsafe ZIP path rejected: ' + entry);
      }
    }
    const { execFileSync } = awaitlessRequireChild();
    execFileSync('unzip', ['-q', zip, '-d', out]);
    const root = findManifest(out);
    if (!root) throw new Error('ZIP does not contain a valid manifest.json (Manifest V2 or V3)');
    const parsed = validManifest(root);
    if (!parsed) throw new Error('Invalid extension manifest');
    const dest = path.join(EXT_DIR, safeName(parsed.manifest.name));
    fs.rmSync(dest, { recursive: true, force: true });
    fs.cpSync(root, dest, { recursive: true, errorOnExist: true, filter: source => !fs.lstatSync(source).isSymbolicLink() });
    return parsed.manifest.name;
  } finally { fs.rmSync(tmp, { recursive: true, force: true }); }
}
// Small wrappers keep child-process use synchronous and local to ZIP installation.
function awaitlessExec(zip) {
  const { execFileSync } = awaitlessRequireChild();
  return execFileSync('unzip', ['-Z1', zip], { encoding: 'utf8', maxBuffer: 16 * 1024 * 1024 });
}
function awaitlessRequireChild() {
  return requireChild;
}
import { execFileSync as childExecFileSync } from 'node:child_process';
const requireChild = { execFileSync: childExecFileSync };

const server = http.createServer(async (req, res) => {
  const url = new URL(req.url, 'http://localhost');
  try {
    if (url.pathname.startsWith('/api/')) {
      if (req.method === 'OPTIONS') {
        res.writeHead(204, {
          'access-control-allow-origin': '*',
          'access-control-allow-methods': 'GET, POST, OPTIONS',
          'access-control-allow-headers': 'Authorization, Content-Type',
          'access-control-max-age': '600'
        });
        return res.end();
      }
      if (!authorized(req, url)) return json(res, 401, { error: 'Unauthorized' });
      if (req.method === 'GET' && url.pathname === '/api/state') {
        return json(res, 200, { running: !!context, browser: 'Chromium (Playwright persistent profile)', extensions: extensions(), maxSessionHours: 6 });
      }
      if (req.method === 'POST' && url.pathname === '/api/extensions/zip') {
        const name = installZip(await readBody(req));
        return json(res, 200, { ok: true, installed: name, extensions: extensions(), restartRequired: true });
      }
      if (req.method === 'POST' && url.pathname === '/api/extensions/file') {
        const rel = (url.searchParams.get('path') || '').replace(/\\/g, '/');
        const parts = rel.split('/').filter(Boolean);
        if (!parts.length || rel.startsWith('/') || parts.some(p => p === '.' || p === '..')) return json(res, 400, { error: 'Invalid extension path' });
        const base = safeName(parts.shift());
        const dest = path.resolve(EXT_DIR, base, ...parts.map(safeName));
        if (!dest.startsWith(path.resolve(EXT_DIR) + path.sep)) return json(res, 400, { error: 'Invalid destination' });
        const data = await readBody(req);
        fs.mkdirSync(path.dirname(dest), { recursive: true });
        fs.writeFileSync(dest, data);
        return json(res, 200, { ok: true, bytes: data.length });
      }
      if (req.method === 'POST' && url.pathname === '/api/extensions/remove') {
        const body = JSON.parse((await readBody(req, 1024 * 1024)).toString('utf8') || '{}');
        const id = safeName(body.id);
        if (!id || id === '.' || id === '..') return json(res, 400, { error: 'Invalid extension ID' });
        fs.rmSync(path.join(EXT_DIR, id), { recursive: true, force: true });
        return json(res, 200, { ok: true, extensions: extensions(), restartRequired: true });
      }
      if (req.method === 'POST' && url.pathname === '/api/extensions/reload') {
        const list = extensions();
        if (list.some(x => !x.enabled)) return json(res, 400, { error: 'Some extensions have missing files; inspect missing_files in /api/state', extensions: list });
        await launchBrowser();
        return json(res, 200, { ok: true, extensions: extensions() });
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
  } catch (e) {
    console.error(e);
    return json(res, 400, { error: e.message || 'Runtime error' });
  }
});
server.on('upgrade', (req, socket, head) => {
  const url = new URL(req.url, 'http://localhost');
  if (url.pathname !== '/websockify' || url.searchParams.get('token') !== TOKEN) {
    socket.write('HTTP/1.1 401 Unauthorized\r\nConnection: close\r\n\r\n'); socket.destroy(); return;
  }
  const upstream = net.connect(VNC_PROXY_PORT, '127.0.0.1');
  upstream.on('connect', () => {
    const lines = ['GET ' + req.url + ' HTTP/1.1', ...Object.entries(req.headers).map(([k,v]) => k + ': ' + v), '', ''];
    upstream.write(lines.join('\r\n'));
    if (head?.length) upstream.write(head);
    socket.pipe(upstream); upstream.pipe(socket);
  });
  upstream.on('error', () => socket.destroy());
  socket.on('error', () => upstream.destroy());
});
await launchBrowser();
server.listen(PORT, '0.0.0.0', () => console.log('LuqBr runtime listening on ' + PORT));
process.on('SIGTERM', async () => {
  if (context) await context.close().catch(() => {});
  server.close(() => process.exit(0));
});
