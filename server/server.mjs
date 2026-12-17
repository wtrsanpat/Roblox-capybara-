// My Capybara Farm — local dev server: Vite (dev) / static dist (prod) + multiplayer WebSocket + leaderboard API.
import http from 'node:http';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { WebSocketServer } from 'ws';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const root = path.resolve(__dirname, '..');
const isProd = process.env.NODE_ENV === 'production' || process.argv.includes('--prod');
const port = Number(process.env.PORT || 5173);
const distDir = path.join(root, 'dist');
const dataDir = path.join(__dirname, 'data');
const profilesPath = path.join(dataDir, 'players.json');

// ---------------------------------------------------------------------------
// Shared "profiles" (last seen stats per farmer name) — powers the leaderboard
// ---------------------------------------------------------------------------
let profiles = {};
try { profiles = JSON.parse(fs.readFileSync(profilesPath, 'utf8')) || {}; } catch { profiles = {}; }
let saveProfileTimer = null;

function scheduleProfileSave() {
  if (saveProfileTimer) return;
  saveProfileTimer = setTimeout(() => {
    saveProfileTimer = null;
    try {
      fs.mkdirSync(dataDir, { recursive: true });
      fs.writeFileSync(profilesPath, JSON.stringify(profiles, null, 2));
    } catch (err) { console.warn('[server] could not save profiles:', err.message); }
  }, 1500);
}

function leaderboard() {
  const merged = new Map();
  for (const [name, p] of Object.entries(profiles)) merged.set(name, { name, money: Number(p.money) || 0, total: Number(p.total) || 0 });
  for (const p of clients.values()) {
    merged.set(p.name, { name: p.name, money: Math.floor(Number(p.money) || 0), total: Number(p.total) || 0 });
  }
  return [...merged.values()].sort((a, b) => b.total - a.total || b.money - a.money).slice(0, 10);
}

// ---------------------------------------------------------------------------
// HTTP: Vite middleware in dev, static dist in production
// ---------------------------------------------------------------------------
let vite = null;
let handler;

if (!isProd) {
  const { createServer } = await import('vite');
  vite = await createServer({
    root,
    server: { middlewareMode: true, hmr: false },
    appType: 'spa',
    logLevel: 'info',
  });
  handler = (req, res) => {
    if (req.url && req.url.startsWith('/api/leaderboard')) return sendLeaderboard(res);
    vite.middlewares(req, res);
  };
} else {
  const mime = {
    '.html': 'text/html; charset=utf-8', '.js': 'text/javascript; charset=utf-8', '.mjs': 'text/javascript; charset=utf-8',
    '.css': 'text/css; charset=utf-8', '.json': 'application/json', '.png': 'image/png', '.jpg': 'image/jpeg',
    '.svg': 'image/svg+xml', '.wasm': 'application/wasm', '.ico': 'image/x-icon', '.map': 'application/json',
  };
  handler = (req, res) => {
    if (req.url && req.url.startsWith('/api/leaderboard')) return sendLeaderboard(res);
    const rawPath = decodeURIComponent((req.url || '/').split('?')[0]);
    let filePath = path.join(distDir, rawPath === '/' ? 'index.html' : rawPath);
    if (!filePath.startsWith(distDir)) { res.writeHead(403); res.end('Forbidden'); return; }
    if (!fs.existsSync(filePath) || fs.statSync(filePath).isDirectory()) filePath = path.join(distDir, 'index.html');
    fs.readFile(filePath, (err, buf) => {
      if (err) { res.writeHead(404); res.end('Not found'); return; }
      res.writeHead(200, { 'Content-Type': mime[path.extname(filePath)] || 'application/octet-stream', 'Cache-Control': 'no-cache' });
      res.end(buf);
    });
  };
}

function sendLeaderboard(res) {
  res.writeHead(200, { 'Content-Type': 'application/json', 'Cache-Control': 'no-store' });
  res.end(JSON.stringify(leaderboard()));
}

const server = http.createServer(handler);

// ---------------------------------------------------------------------------
// WebSocket multiplayer (single shared room)
// ---------------------------------------------------------------------------
const wss = new WebSocketServer({ noServer: true });
const clients = new Map(); // ws -> player
let nextId = 1;
let dirty = false;

server.on('upgrade', (req, socket, head) => {
  let pathname = '/';
  try { pathname = new URL(req.url, 'http://localhost').pathname; } catch { /* ignore */ }
  if (pathname !== '/ws') { socket.destroy(); return; }
  wss.handleUpgrade(req, socket, head, (ws) => wss.emit('connection', ws, req));
});

function roster() {
  return [...clients.values()].map((p) => ({
    id: p.id, name: p.name, color: p.color, money: p.money,
    owned: p.owned, total: p.total,
    px: p.px, pz: p.pz, area: p.area, visiting: p.visiting,
    heading: p.heading, moving: p.moving,
  }));
}

function send(ws, msg) {
  if (ws.readyState !== 1) return;
  try { ws.send(JSON.stringify(msg)); } catch { /* ignore */ }
}

function broadcast(msg, exceptWs = null) {
  const raw = JSON.stringify(msg);
  for (const ws of clients.keys()) {
    if (ws === exceptWs) continue;
    if (ws.readyState === 1) { try { ws.send(raw); } catch { /* ignore */ } }
  }
}

const clampNum = (v, min, max, fb = 0) => {
  const n = Number(v);
  if (!Number.isFinite(n)) return fb;
  return Math.max(min, Math.min(max, n));
};
const cleanName = (v) => String(v ?? '').replace(/[^\w \-.]/g, '').trim().slice(0, 16) || 'Farmer';
const cleanArea = (v) => (v === 'island' || v === 'visiting' ? v : 'farm');

wss.on('connection', (ws) => {
  ws.isAlive = true;
  ws.on('pong', () => { ws.isAlive = true; });

  ws.on('message', (data) => {
    let msg;
    try { msg = JSON.parse(String(data)); } catch { return; }
    if (!msg || typeof msg !== 'object') return;
    let p = clients.get(ws);

    if (msg.t === 'hello') {
      if (p) return; // already greeted
      p = {
        id: nextId++, ws,
        name: cleanName(msg.name), color: Math.floor(clampNum(msg.color, 0, 7)),
        money: 0, owned: [], total: 0,
        px: 0, pz: 0, area: 'farm', visiting: null,
        heading: 0, moving: false,
        lastSeen: Date.now(),
      };
      clients.set(ws, p);
      const others = roster().filter((r) => r.id !== p.id);
      send(ws, { t: 'welcome', id: p.id, players: roster() });
      broadcast({ t: 'join', player: { id: p.id, name: p.name } }, ws);
      console.log(`[ws] ${p.name} (#${p.id}) joined — ${clients.size} online`);
      dirty = true;
      return;
    }

    if (!p) return; // must say hello first

    if (msg.t === 'state' && msg.s && typeof msg.s === 'object') {
      const s = msg.s;
      p.lastSeen = Date.now();
      p.name = cleanName(s.name);
      p.color = Math.floor(clampNum(s.color, 0, 7));
      p.money = Math.max(0, Number.isFinite(Number(s.money)) ? Math.floor(Number(s.money)) : p.money);
      p.owned = Array.isArray(s.owned) ? s.owned.slice(0, 80).map((t) => Math.floor(clampNum(t, 1, 8, 1))) : p.owned;
      p.total = Math.max(0, Math.floor(clampNum(s.total, 0, 100000)));
      p.px = clampNum(s.px, -100, 100, 0);
      p.pz = clampNum(s.pz, -100, 100, 0);
      p.area = cleanArea(s.area);
      p.visiting = p.area === 'visiting' ? Math.floor(clampNum(s.visiting, 0, 1e9, 0)) || null : null;
      p.heading = clampNum(s.heading, -1000, 1000, 0);
      p.moving = !!s.moving;
      profiles[p.name] = { name: p.name, money: p.money, total: p.total, lastSeen: Date.now() };
      scheduleProfileSave();
      dirty = true;
    }
  });

  ws.on('close', () => {
    const p = clients.get(ws);
    if (p) {
      clients.delete(ws);
      broadcast({ t: 'leave', id: p.id });
      console.log(`[ws] ${p.name} (#${p.id}) left — ${clients.size} online`);
      dirty = true;
    }
  });
  ws.on('error', () => { try { ws.close(); } catch { /* ignore */ } });
});

// Broadcast roster ~8 times a second when something changed
setInterval(() => {
  if (!dirty) return;
  dirty = false;
  broadcast({ t: 'roster', players: roster() });
}, 125);

// Sweep players whose tab died without a clean close (stale ghosts in the roster)
setInterval(() => {
  const now = Date.now();
  for (const [ws, p] of [...clients.entries()]) {
    if (now - p.lastSeen > 25000) {
      clients.delete(ws);
      try { ws.terminate(); } catch { /* ignore */ }
      broadcast({ t: 'leave', id: p.id });
      console.log(`[ws] ${p.name} (#${p.id}) timed out — ${clients.size} online`);
      dirty = true;
    }
  }
}, 4000);

// Heartbeat to clean up dead sockets
setInterval(() => {
  for (const ws of wss.clients) {
    if (ws.isAlive === false) { ws.terminate(); continue; }
    ws.isAlive = false;
    try { ws.ping(); } catch { /* ignore */ }
  }
}, 10000);

server.listen(port, () => {
  console.log(`\n  My Capybara Farm running at  http://localhost:${port}`);
  console.log(`  Mode: ${isProd ? 'production (dist/)' : 'development (Vite)'}`);
  console.log('  Open a second browser tab to test friends, visits and the friend boost.\n');
});

process.on('SIGINT', async () => {
  if (saveProfileTimer) { clearTimeout(saveProfileTimer); }
  try { fs.mkdirSync(dataDir, { recursive: true }); fs.writeFileSync(profilesPath, JSON.stringify(profiles, null, 2)); } catch { /* ignore */ }
  if (vite) await vite.close().catch(() => {});
  process.exit(0);
});
