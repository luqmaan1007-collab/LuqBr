import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import { execFileSync } from 'node:child_process';
import { chromium } from 'playwright';
import { WebSocketServer, WebSocket } from 'ws';
import wrtc from '@roamhq/wrtc';
import { Synq, SynqCall, createDeviceId } from '@luqmaan772/synq-core';
import { spawn } from 'node:child_process';

const PORT = Number(process.env.PORT || 8090);
const TOKEN = process.env.LUQBR_ACCESS_PASSWORD || '';
const EXT_DIR = path.join(os.homedir(), 'luqbr-extensions');
const PROFILE = path.join(os.homedir(), 'luqbr-profile');
const MAX_UPLOAD = 250 * 1024 * 1024;
const VIEWPORT = { width: 720, height: 1600 };
const runtimeDeviceId = createDeviceId();
const mobilePeers = new Map();
const activeCalls = new Map();
const peerConnections = new Map();
const synqTransport = { id: 'luqbr-webrtc-signaling', async send(peerId, packet) { const socket = mobilePeers.get(peerId); if (!socket || socket.readyState !== WebSocket.OPEN) throw new Error('Peer signaling socket unavailable'); socket.send(JSON.stringify({ type: 'synq', packet })); } };
const synq = new Synq({ deviceId: runtimeDeviceId, transport: synqTransport });
let callMedia;
const synqCall = new SynqCall({ start: async (peerId, callId) => startWebRtcCall(peerId, callId), stop: async callId => stopWebRtcCall(callId) });
let videoSource = null, ffmpegProcess = null, rawBuffer = Buffer.alloc(0);
const pendingIce = new Map();
const MOBILE_HTML = fs.readFileSync(new URL('./mobile.html', import.meta.url), 'utf8');
fs.mkdirSync(EXT_DIR, { recursive: true });
fs.mkdirSync(PROFILE, { recursive: true });
if (TOKEN.length < 16) { console.error('LUQBR_ACCESS_PASSWORD must be at least 16 characters.'); process.exit(1); }

let context = null, browserPage = null, starting = null, browserStartupError = null;
const streams = new Set();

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
  const check = p => { if (typeof p === 'string' && !fs.existsSync(path.resolve(dir, p))) missing.push(p); };
  for (const cs of (m.content_scripts || [])) for (const p of [...(cs.js || []), ...(cs.css || [])]) check(p);
  if (m.background?.service_worker) check(m.background.service_worker);
  for (const p of (m.background?.scripts || [])) check(p);
  check(m.action?.default_popup); check(m.browser_action?.default_popup);
  check(m.options_page); check(m.options_ui?.page);
  return { manifest: m, missing };
}
function extensions() {
  return fs.readdirSync(EXT_DIR, { withFileTypes: true }).filter(x => x.isDirectory()).flatMap(ent => {
    const dir = path.join(EXT_DIR, ent.name), parsed = validManifest(dir);
    if (!parsed) return [];
    const m = parsed.manifest;
    return [{ id: ent.name, name: m.name, version: m.version, manifest_version: Number(m.manifest_version),
      description: m.description || '', permissions: m.permissions || [], host_permissions: m.host_permissions || [],
      content_script_matches: [...new Set((m.content_scripts || []).flatMap(x => x.matches || []))],
      content_scripts: (m.content_scripts || []).length, background: m.background || null,
      missing_files: parsed.missing, enabled: parsed.missing.length === 0 }];
  });
}
function findManifest(dir, depth = 6) {
  if (fs.existsSync(path.join(dir, 'manifest.json'))) return dir;
  if (!depth) return null;
  for (const ent of fs.readdirSync(dir, { withFileTypes: true })) {
    if (ent.isDirectory() && !ent.isSymbolicLink()) { const found = findManifest(path.join(dir, ent.name), depth - 1); if (found) return found; }
  }
  return null;
}
async function launchBrowser() {
  if (starting) return starting;
  starting = (async () => {
    const previousUrl = browserPage?.url();
    if (context) { await context.close().catch(() => {}); context = null; browserPage = null; }
    const dirs = extensions().filter(x => x.enabled).map(x => path.join(EXT_DIR, x.id));
    const args = ['--no-sandbox','--disable-dev-shm-usage','--no-first-run','--no-default-browser-check','--disable-background-networking','--window-size=720,1600','--start-maximized'];
    if (dirs.length) args.push('--disable-extensions-except=' + dirs.join(','), '--load-extension=' + dirs.join(','));
    context = await chromium.launchPersistentContext(PROFILE, {
      headless: false, viewport: VIEWPORT, deviceScaleFactor: 1, isMobile: true, hasTouch: true,
      args, ignoreDefaultArgs: ['--disable-extensions']
    });
    const pages = context.pages();
    browserPage = pages[0] || await context.newPage();
    if (previousUrl && /^https?:\/\//i.test(previousUrl)) await browserPage.goto(previousUrl, { waitUntil: 'domcontentloaded' }).catch(() => {});
    else if (!browserPage.url() || browserPage.url() === 'about:blank') await browserPage.goto('https://www.google.com', { waitUntil: 'domcontentloaded' });
  })();
  try { await starting; } finally { starting = null; }
}
async function readBody(req, max = MAX_UPLOAD) {
  const chunks = []; let size = 0;
  for await (const chunk of req) { size += chunk.length; if (size > max) throw new Error('Upload exceeds 250 MB limit'); chunks.push(chunk); }
  return Buffer.concat(chunks);
}
function installZip(data) {
  const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'luqbr-zip-'));
  try {
    const zip = path.join(tmp, 'extension.zip'), out = path.join(tmp, 'out');
    fs.writeFileSync(zip, data); fs.mkdirSync(out);
    const entries = execFileSync('unzip', ['-Z1', zip], { encoding: 'utf8', maxBuffer: 16 * 1024 * 1024 }).split('\n').filter(Boolean);
    for (const entry of entries) {
      const normalized = entry.replace(/\\/g, '/');
      if (normalized.startsWith('/') || /^[A-Za-z]:/.test(normalized) || normalized.split('/').some(p => p === '..')) throw new Error('Unsafe ZIP path rejected: ' + entry);
    }
    execFileSync('unzip', ['-q', zip, '-d', out]);
    const root = findManifest(out);
    if (!root) throw new Error('ZIP does not contain a valid manifest.json (Manifest V2 or V3)');
    const parsed = validManifest(root);
    if (!parsed) throw new Error('Invalid extension manifest');
    const dest = path.join(EXT_DIR, safeName(parsed.manifest.name));
    fs.rmSync(dest, { recursive: true, force: true });
    fs.cpSync(root, dest, { recursive: true, filter: source => !fs.lstatSync(source).isSymbolicLink() });
    return parsed.manifest.name;
  } finally { fs.rmSync(tmp, { recursive: true, force: true }); }
}
async function handleInput(msg) {
  if (!browserPage || !context) return;
  if (msg.desktop) {
    const keyMap = { Space: 'space', Control: 'ctrl', Shift: 'shift', Escape: 'Escape', Tab: 'Tab', Backspace: 'BackSpace', ArrowUp: 'Up', ArrowDown: 'Down', ArrowLeft: 'Left', ArrowRight: 'Right' };
    const rawKey=String(msg.key||''); const key=keyMap[rawKey] || (/^[A-Z]$/.test(rawKey)?rawKey.toLowerCase():rawKey);
    if (['keydown', 'keyup'].includes(msg.type) && /^(space|ctrl|shift|Escape|Tab|BackSpace|Up|Down|Left|Right|[A-Za-z0-9])$/.test(key)) {
      await new Promise((resolve, reject) => {
        const child = spawn('xdotool', [msg.type, key], { stdio: 'ignore' });
        child.once('error', reject); child.once('exit', code => code === 0 ? resolve() : reject(new Error('xdotool key input failed: ' + code)));
      });
    } else if (msg.type === 'mousebutton') {
      const button = msg.button === 'right' ? '3' : msg.button === 'middle' ? '2' : '1';
      await new Promise((resolve, reject) => {
        const child = spawn('xdotool', [msg.phase === 'down' ? 'mousedown' : 'mouseup', button], { stdio: 'ignore' });
        child.once('error', reject); child.once('exit', code => code === 0 ? resolve() : reject(new Error('xdotool mouse input failed: ' + code)));
      });
    } else if (msg.type === 'wheel') {
      const button = Number(msg.dy || 0) < 0 ? '4' : '5';
      await new Promise((resolve, reject) => {
        const child = spawn('xdotool', ['click', '--repeat', String(Math.min(8, Math.max(1, Math.ceil(Math.abs(Number(msg.dy || 0)) / 100)))), button], { stdio: 'ignore' });
        child.once('error', reject); child.once('exit', code => code === 0 ? resolve() : reject(new Error('xdotool wheel input failed: ' + code)));
      });
    }
    return;
  }
  if (msg.type === 'navigate') { if (!/^https?:\/\//i.test(String(msg.url || ''))) throw new Error('Only http and https URLs are supported'); await browserPage.goto(msg.url, { waitUntil: 'domcontentloaded' }); return; }
  if (msg.type === 'back') { await browserPage.goBack({ waitUntil: 'domcontentloaded' }).catch(() => {}); return; }
  if (msg.type === 'forward') { await browserPage.goForward({ waitUntil: 'domcontentloaded' }).catch(() => {}); return; }
  if (msg.type === 'reload') { await browserPage.reload({ waitUntil: 'domcontentloaded' }).catch(() => {}); return; }
  if (msg.type === 'newtab') { browserPage = await context.newPage(); await browserPage.goto('https://www.google.com', { waitUntil: 'domcontentloaded' }); return; }
  const p = browserPage;
  const x = Math.max(0, Math.min(VIEWPORT.width, Number(msg.x || 0) * VIEWPORT.width));
  const y = Math.max(0, Math.min(VIEWPORT.height, Number(msg.y || 0) * VIEWPORT.height));
  if (msg.type === 'tap') await p.mouse.click(x, y);
  else if (msg.type === 'move') await p.mouse.move(x, y);
  else if (msg.type === 'down') await p.mouse.down();
  else if (msg.type === 'up') await p.mouse.up();
  else if (msg.type === 'wheel') await p.mouse.wheel(Number(msg.dx || 0), Number(msg.dy || 0));
  else if (msg.type === 'text') await p.keyboard.insertText(String(msg.text || '').slice(0, 4000));
  else if (msg.type === 'key') {
    const key = String(msg.key || '').slice(0, 40);
    const allowed = new Set(['Enter','Tab','Escape','Backspace','Delete','ArrowUp','ArrowDown','ArrowLeft','ArrowRight','Home','End','PageUp','PageDown',' ','Space','Control','Shift','Alt']);
    if (allowed.has(key) || /^[a-zA-Z0-9]$/.test(key)) await p.keyboard.press(key === ' ' ? 'Space' : key);
  } else if (msg.type === 'keydown' || msg.type === 'keyup') {
    const key = String(msg.key || '').slice(0, 40);
    const allowed = new Set(['Enter','Tab','Escape','Backspace','Delete','ArrowUp','ArrowDown','ArrowLeft','ArrowRight','Home','End','PageUp','PageDown',' ','Space','Control','Shift','Alt','ControlLeft','ControlRight','ShiftLeft','ShiftRight','AltLeft','AltRight']);
    if (allowed.has(key) || /^[a-zA-Z0-9]$/.test(key)) await p.keyboard[msg.type === 'keydown' ? 'down' : 'up'](key === ' ' ? 'Space' : key);
  } else if (msg.type === 'mousebutton') {
    const button = ['left','right','middle'].includes(msg.button) ? msg.button : 'left';
    if (msg.phase === 'down') await p.mouse.down({button}); else await p.mouse.up({button});
  } else if (msg.type === 'touch') {
    const session = await context.newCDPSession(p);
    const phase = ({start:'touchStart',move:'touchMove',end:'touchEnd',cancel:'touchCancel'})[msg.phase];
    if (phase) await session.send('Input.dispatchTouchEvent', { type: phase, touchPoints: phase === 'touchEnd' || phase === 'touchCancel' ? [] : [{ x, y, id: 1, radiusX: 2, radiusY: 2, force: 1 }] });
    await session.detach().catch(() => {});
  }
}
function sendRtc(peerId, payload) {
  const socket = mobilePeers.get(peerId);
  if (!socket || socket.readyState !== WebSocket.OPEN) throw new Error('Mobile signaling socket unavailable');
  socket.send(JSON.stringify({ type: 'rtc', payload }));
}
function startCapture() {
  if (ffmpegProcess && !ffmpegProcess.killed) return;
  const frameBytes = VIEWPORT.width * VIEWPORT.height * 3 / 2;
  rawBuffer = Buffer.alloc(0);
  ffmpegProcess = spawn('ffmpeg', ['-hide_banner','-loglevel','error','-f','x11grab','-framerate','24','-video_size',`${VIEWPORT.width}x${VIEWPORT.height}`,'-i',process.env.DISPLAY || ':99','-an','-vf','format=yuv420p','-f','rawvideo','-pix_fmt','yuv420p','pipe:1']);
  ffmpegProcess.stdout.on('data', chunk => {
    rawBuffer = rawBuffer.length ? Buffer.concat([rawBuffer, chunk]) : chunk;
    while (rawBuffer.length >= frameBytes) {
      const frame = rawBuffer.subarray(0, frameBytes);
      rawBuffer = rawBuffer.subarray(frameBytes);
      try { videoSource?.onFrame({ width: VIEWPORT.width, height: VIEWPORT.height, data: new Uint8Array(frame) }); } catch {}
    }
  });
  ffmpegProcess.stderr.on('data', data => console.error('[ffmpeg]', data.toString().trim()));
  ffmpegProcess.on('exit', code => { console.error('Screen capture exited:', code); ffmpegProcess = null; });
}
async function startWebRtcCall(peerId, callId) {
  if (peerConnections.has(callId)) return;
  const pc = new wrtc.RTCPeerConnection({ iceServers: [{ urls: 'stun:stun.l.google.com:19302' }, { urls: 'stun:stun.cloudflare.com:3478' }] });
  peerConnections.set(callId, pc);
  videoSource = new wrtc.nonstandard.RTCVideoSource();
  const track = videoSource.createTrack();
  // Attach an explicit MediaStream so the browser receives a populated event.streams[0].
  const mediaStream = new wrtc.MediaStream([track]);
  pc.addTrack(track, mediaStream);
  startCapture();
  pc.onicecandidate = event => { if (event.candidate) sendRtc(peerId, { callId, candidate: event.candidate.toJSON() }); };
  pc.ondatachannel = event => {
    const channel = event.channel;
    channel.onmessage = async e => { try { await handleInput(JSON.parse(String(e.data))); } catch(err) { console.error('Data channel input:', err.message); } };
  };
  pc.onconnectionstatechange = () => console.log('[WebRTC]', callId, 'connection=', pc.connectionState, 'ice=', pc.iceConnectionState, 'signaling=', pc.signalingState);
  pc.oniceconnectionstatechange = () => console.log('[WebRTC]', callId, 'ICE=', pc.iceConnectionState);
  pc.onicecandidateerror = e => console.error('[WebRTC] ICE candidate error', e.errorCode, e.errorText, e.url || '');
  activeCalls.set(callId, { peerId, pc, track });
}
async function stopWebRtcCall(callId) {
  const call = activeCalls.get(callId);
  if (call) { call.track.stop(); await call.pc.close().catch(()=>{}); activeCalls.delete(callId); peerConnections.delete(callId); }
  if (!activeCalls.size && ffmpegProcess) { ffmpegProcess.kill('SIGTERM'); ffmpegProcess = null; videoSource = null; }
}
async function handleRtcMessage(peerId, payload) {
  const callId = payload.callId;
  if (!callId) throw new Error('Missing WebRTC call ID');
  if (payload.offer) {
    await startWebRtcCall(peerId, callId);
    const call = activeCalls.get(callId);
    await call.pc.setRemoteDescription(new wrtc.RTCSessionDescription(payload.offer));
    for (const candidate of pendingIce.get(callId) || []) await call.pc.addIceCandidate(new wrtc.RTCIceCandidate(candidate)).catch(err => console.error('[WebRTC] queued ICE:', err.message));
    pendingIce.delete(callId);
    const answer = await call.pc.createAnswer();
    await call.pc.setLocalDescription(answer);
    sendRtc(peerId, { callId, answer: call.pc.localDescription });
  } else if (payload.candidate) {
    const call = activeCalls.get(callId);
    if (!call || !call.pc.remoteDescription) { const queue = pendingIce.get(callId) || []; queue.push(payload.candidate); pendingIce.set(callId, queue); }
    else await call.pc.addIceCandidate(new wrtc.RTCIceCandidate(payload.candidate)).catch(err => console.error('[WebRTC] ICE candidate rejected:', err.message));
  } else if (payload.hangup) await stopWebRtcCall(callId);
}
const server = http.createServer(async (req, res) => {
  const url = new URL(req.url, 'http://localhost');
  try {
    if (url.pathname.startsWith('/api/')) {
      if (req.method === 'OPTIONS') { res.writeHead(204, { 'access-control-allow-origin':'*','access-control-allow-methods':'GET, POST, OPTIONS','access-control-allow-headers':'Authorization, Content-Type','access-control-max-age':'600' }); return res.end(); }
      if (!authorized(req, url)) return json(res, 401, { error: 'Unauthorized' });
      if (req.method === 'GET' && url.pathname === '/api/state') return json(res, 200, { running: !!context, browser: 'Chromium remote mobile stream', viewport: VIEWPORT, extensions: extensions(), maxSessionHours: 6 });
      if (req.method === 'POST' && url.pathname === '/api/extensions/zip') {
        const name = installZip(await readBody(req)); return json(res, 200, { ok:true, installed:name, extensions:extensions(), restartRequired:true });
      }
      if (req.method === 'POST' && url.pathname === '/api/extensions/file') {
        const rel = (url.searchParams.get('path') || '').replace(/\\/g, '/'), parts = rel.split('/').filter(Boolean);
        if (!parts.length || rel.startsWith('/') || parts.some(p => p === '.' || p === '..')) return json(res,400,{error:'Invalid extension path'});
        const base = safeName(parts.shift()), dest = path.resolve(EXT_DIR, base, ...parts.map(safeName));
        if (!dest.startsWith(path.resolve(EXT_DIR) + path.sep)) return json(res,400,{error:'Invalid destination'});
        const data = await readBody(req); fs.mkdirSync(path.dirname(dest),{recursive:true}); fs.writeFileSync(dest,data);
        return json(res,200,{ok:true,bytes:data.length});
      }
      if (req.method === 'POST' && url.pathname === '/api/extensions/remove') {
        const body = JSON.parse((await readBody(req,1024*1024)).toString('utf8') || '{}'), id = safeName(body.id);
        if (!id || id === '.' || id === '..') return json(res,400,{error:'Invalid extension ID'});
        fs.rmSync(path.join(EXT_DIR,id),{recursive:true,force:true}); return json(res,200,{ok:true,extensions:extensions(),restartRequired:true});
      }
      if (req.method === 'POST' && url.pathname === '/api/extensions/reload') {
        const list = extensions(); if (list.some(x => !x.enabled)) return json(res,400,{error:'Some extensions have missing files',extensions:list});
        await launchBrowser(); return json(res,200,{ok:true,extensions:extensions()});
      }
      if (req.method === 'POST' && url.pathname === '/api/desktop/mode') {
        const body = JSON.parse((await readBody(req, 64 * 1024)).toString('utf8') || '{}');
        const mode = String(body.mode || '').toLowerCase();
        if (!['linux', 'windows', 'macos'].includes(mode)) return json(res, 400, { error: 'Choose Linux, Windows-compatible, or macOS-style desktop.' });
        try {
          const output = execFileSync('bash', [new URL('../scripts/set-desktop-mode.sh', import.meta.url).pathname, mode], { encoding: 'utf8', timeout: 150000, stdio: ['ignore', 'pipe', 'pipe'] });
          const labels = { linux: 'Linux desktop', windows: 'Windows-compatible Wine desktop', macos: 'macOS-inspired Linux desktop' };
          return json(res, 200, { ok: true, mode, message: output.trim() || labels[mode] + ' selected.' });
        } catch (error) {
          const message = [error.stdout, error.stderr, error.message].filter(Boolean).join('\\n').trim();
          return json(res, 409, { error: message || 'This desktop mode is unavailable on the current runner.' });
        }
      }
      if (req.method === 'POST' && url.pathname === '/api/game/launch') {
        const body = JSON.parse((await readBody(req, 1024 * 1024)).toString('utf8') || '{}');
        const game = String(body.game || '').toLowerCase();
        if (!['roblox', 'chess', 'cs2', 'chrome'].includes(game)) return json(res, 400, { error: 'Choose Roblox, CS2, Chrome, or Chess.com. Fortnite is not available.' });
        try {
          if (game === 'chess') { if (!context) await launchBrowser(); browserPage = context.pages()[0] || await context.newPage(); await browserPage.goto('https://www.chess.com', { waitUntil: 'domcontentloaded' }); return json(res, 200, { ok:true, game, message:'Chess.com opened in the remote browser.' }); }
          const output = execFileSync('bash', [new URL('../scripts/launch-game.sh', import.meta.url).pathname, game], { encoding: 'utf8', timeout: 15000, stdio: ['ignore', 'pipe', 'pipe'] });
          return json(res, 200, { ok: true, game, message: output.trim() || 'Launch command started.' });
        } catch (error) {
          const message = [error.stdout, error.stderr, error.message].filter(Boolean).join('\n').trim();
          return json(res, 409, { error: message || 'This game is not installed or supported on this host.' });
        }
      }
      if (req.method === 'POST' && url.pathname === '/api/navigate') {
        const body = JSON.parse((await readBody(req,1024*1024)).toString('utf8') || '{}');
        if (!body.url || !/^https?:\/\//i.test(body.url)) return json(res,400,{error:'Use an http:// or https:// URL'});
        if (!context) await launchBrowser(); browserPage = context.pages()[0] || await context.newPage();
        await browserPage.goto(body.url,{waitUntil:'domcontentloaded'}); return json(res,200,{ok:true,url:browserPage.url()});
      }
      return json(res,404,{error:'Unknown API route'});
    }
    if (url.pathname === '/health') return json(res,200,{ok:true,service:'LuqBr desktop runtime',browserReady:!!context,browserError:browserStartupError,signaling:'/stream',media:'VNC primary; WebRTC optional'});
    if (url.pathname === '/' || url.pathname === '/mobile') { res.writeHead(200, {'content-type':'text/html; charset=utf-8','cache-control':'no-store'}); return res.end(MOBILE_HTML); }
    return json(res,404,{error:'Not found'});
  } catch(e) { console.error(e); return json(res,400,{error:e.message || 'Runtime error'}); }
});
const wss = new WebSocketServer({ noServer:true, maxPayload:1024*1024 });
server.on('upgrade',(req,socket,head) => {
  const url = new URL(req.url,'http://localhost');
  if (url.pathname !== '/stream' || url.searchParams.get('token') !== TOKEN) { socket.write('HTTP/1.1 401 Unauthorized\r\nConnection: close\r\n\r\n'); socket.destroy(); return; }
  wss.handleUpgrade(req,socket,head,ws => wss.emit('connection',ws));
});
wss.on('connection', ws => {
  streams.add(ws);
  ws.send(JSON.stringify({ type:'welcome', runtimeDeviceId, viewport:VIEWPORT, transport:'webrtc', synq:true }));
  let messageQueue = Promise.resolve();
  ws.on('message', raw => {
    messageQueue = messageQueue.then(async () => {
    try {
      const msg = JSON.parse(raw.toString());
      if (msg.type === 'hello' && typeof msg.deviceId === 'string') {
        mobilePeers.set(msg.deviceId, ws);
        ws.deviceId = msg.deviceId;
        synq.addPeer(msg.deviceId);
      } else if (msg.type === 'rtc' && msg.payload) {
        await handleRtcMessage(ws.deviceId, msg.payload);
      } else if (msg.type === 'input') {
        await handleInput(msg.input || {});
      }
    } catch(e) { if (ws.readyState === WebSocket.OPEN) ws.send(JSON.stringify({type:'input-error',message:e.message})); }
    });
  });
  ws.on('close', async () => {
    streams.delete(ws);
    if (ws.deviceId) {
      mobilePeers.delete(ws.deviceId);
      for (const [id, call] of activeCalls) if (call.peerId === ws.deviceId) await synqCall.hangup(id).catch(()=>{});
    }
  });
});
server.listen(PORT,'0.0.0.0',() => {
  console.log('LuqBr runtime listening on '+PORT);
  launchBrowser().then(() => console.log('Chromium desktop ready')).catch(error => console.error('[browser-startup] Chromium could not start:', error?.stack || error));
});
process.on('SIGTERM',async()=>{ for (const ws of streams) ws.close(); for (const id of [...activeCalls.keys()]) await synqCall.hangup(id).catch(()=>{}); if(ffmpegProcess) ffmpegProcess.kill('SIGTERM'); if(context) await context.close().catch(()=>{}); server.close(()=>process.exit(0)); });
