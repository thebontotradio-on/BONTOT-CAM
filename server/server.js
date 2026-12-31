'use strict';

const http = require('node:http');
const fs = require('node:fs');
const path = require('node:path');
const WebSocket = require('ws');

const PORT = Number(process.env.PORT || 8787);
const ROOT = path.resolve(__dirname, '..');
const rooms = new Map();

const server = http.createServer((req, res) => {
  const pathname = decodeURIComponent(new URL(req.url, `http://${req.headers.host || 'localhost'}`).pathname);
  if (pathname === '/' || pathname === '/health') {
    res.writeHead(200, { 'content-type': 'application/json' });
    return res.end(JSON.stringify({ app: 'BONTOT CAM', status: 'signaling-online', version: '0.2.0' }));
  }
  const rel = pathname.replace(/^\/+/, '');
  let file = path.resolve(ROOT, rel);
  if (file.startsWith(ROOT + path.sep) && fs.existsSync(file) && fs.statSync(file).isDirectory()) {
    file = path.join(file, 'index.html');
  }
  if (!file.startsWith(ROOT + path.sep) || !fs.existsSync(file) || !fs.statSync(file).isFile()) {
    res.writeHead(404); return res.end('Not found');
  }
  const ext = path.extname(file);
  const types = { '.html': 'text/html; charset=utf-8', '.js': 'text/javascript; charset=utf-8', '.css': 'text/css; charset=utf-8', '.json': 'application/json; charset=utf-8' };
  res.writeHead(200, { 'content-type': types[ext] || 'application/octet-stream', 'cache-control': 'no-store' });
  fs.createReadStream(file).pipe(res);
});

const wss = new WebSocket.Server({ server, maxPayload: 64 * 1024 });
function send(ws, payload) {
  if (ws.readyState === WebSocket.OPEN) ws.send(JSON.stringify(payload));
}

wss.on('connection', (ws) => {
  let roomId = null;
  let role = null;
  ws.on('message', (raw) => {
    let msg;
    try { msg = JSON.parse(raw.toString()); } catch { return send(ws, { type: 'error', message: 'Invalid JSON' }); }
    if (msg.type === 'join') {
      if (roomId) return send(ws, { type: 'error', message: 'This socket already joined a room' });
      if (typeof msg.room !== 'string' || !/^[A-Za-z0-9_-]{6,32}$/.test(msg.room) || !['sender', 'receiver'].includes(msg.role)) {
        return send(ws, { type: 'error', message: 'Invalid room or role' });
      }
      roomId = msg.room; role = msg.role;
      let room = rooms.get(roomId);
      if (!room) { room = new Map(); rooms.set(roomId, room); }
      if (room.has(role)) { roomId = null; role = null; return send(ws, { type: 'error', message: 'That role is already connected to this room' }); }
      room.set(role, ws);
      send(ws, { type: 'joined', room: roomId, role });
      const peer = room.get(role === 'sender' ? 'receiver' : 'sender');
      if (peer) { send(peer, { type: 'peer-joined', role }); send(ws, { type: 'peer-joined', role: role === 'sender' ? 'receiver' : 'sender' }); }
      return;
    }
    if (!roomId || !['offer', 'answer', 'ice'].includes(msg.type)) return;
    const room = rooms.get(roomId);
    const peer = room && room.get(role === 'sender' ? 'receiver' : 'sender');
    if (peer) send(peer, { type: msg.type, data: msg.data });
  });
  ws.on('close', () => {
    if (!roomId) return;
    const room = rooms.get(roomId);
    if (!room) return;
    if (room.get(role) === ws) room.delete(role);
    for (const peer of room.values()) send(peer, { type: 'peer-left' });
    if (room.size === 0) rooms.delete(roomId);
  });
});

server.listen(PORT, '0.0.0.0', () => console.log(`BONTOT CAM signaling listening on :${PORT}`));
