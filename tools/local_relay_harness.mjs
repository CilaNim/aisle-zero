// Zero-dependency RFC 6455 WebSocket relay matching relay_server/src/main.rs 1-to-1
// Used by tests/verify_crossplay_fps_touch.gd on Windows hosts without Rust/Cargo installed.
import http from 'node:http';
import crypto from 'node:crypto';

const PORT = Number(process.env.PORT || process.argv[2] || 18981);
const PROTO_VERSION = 1;
const MAX_ROOMS = 200;
const MAX_PACKET_BYTES = 65536;
const ALPHABET = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

const rooms = new Map(); // code -> { maxPlayers, nextPeerId, peers: Map<peerId, { socket, platform, playerName }> }

function makeCode() {
  for (let attempt = 0; attempt < 64; attempt++) {
    let c = '';
    for (let i = 0; i < 4; i++) c += ALPHABET[crypto.randomInt(0, ALPHABET.length)];
    if (!rooms.has(c)) return c;
  }
  return 'A7K9';
}

function sendFrame(socket, opcode, payloadBuf) {
  if (socket.destroyed || !socket.writable) return;
  const len = payloadBuf.length;
  let header;
  if (len < 126) {
    header = Buffer.alloc(2);
    header[0] = 0x80 | opcode;
    header[1] = len;
  } else if (len < 65536) {
    header = Buffer.alloc(4);
    header[0] = 0x80 | opcode;
    header[1] = 126;
    header.writeUInt16BE(len, 2);
  } else {
    header = Buffer.alloc(10);
    header[0] = 0x80 | opcode;
    header[1] = 127;
    header.writeBigUInt64BE(BigInt(len), 2);
  }
  socket.write(Buffer.concat([header, payloadBuf]));
}

function sendJson(socket, obj) {
  sendFrame(socket, 0x01, Buffer.from(JSON.stringify(obj), 'utf8'));
}

function sanitizePlatform(raw) {
  const s = String(raw || '').trim().toLowerCase();
  return s === 'android' || s === 'ios' ? s : 'pc';
}

const server = http.createServer((req, res) => {
  if (req.url === '/health') {
    res.writeHead(200, { 'Content-Type': 'text/plain' });
    res.end('ok');
    return;
  }
  res.writeHead(404);
  res.end('not found');
});

server.on('upgrade', (req, socket) => {
  if (!req.url || !req.url.startsWith('/ws')) {
    socket.destroy();
    return;
  }
  const key = req.headers['sec-websocket-key'];
  if (!key) {
    socket.destroy();
    return;
  }
  const accept = crypto
    .createHash('sha1')
    .update(key + '258EAFA5-E914-47DA-95CA-C5AB0DC85B11')
    .digest('base64');
  socket.write(
    'HTTP/1.1 101 Switching Protocols\r\n' +
      'Upgrade: websocket\r\n' +
      'Connection: Upgrade\r\n' +
      `Sec-WebSocket-Accept: ${accept}\r\n\r\n`
  );

  let buf = Buffer.alloc(0);
  let roomCode = null;
  let myPeerId = 0;

  function cleanup() {
    if (!roomCode) return;
    const room = rooms.get(roomCode);
    if (!room) return;
    if (myPeerId === 1) {
      rooms.delete(roomCode);
      for (const [pid, ph] of room.peers.entries()) {
        if (pid !== 1) sendJson(ph.socket, { type: 'host_disconnected' });
      }
    } else {
      room.peers.delete(myPeerId);
      for (const ph of room.peers.values()) {
        sendJson(ph.socket, { type: 'peer_disconnected', peer_id: myPeerId });
      }
      if (room.peers.size === 0) rooms.delete(roomCode);
    }
    roomCode = null;
    myPeerId = 0;
  }

  function handleMessage(opcode, payload) {
    if (opcode === 0x08) {
      cleanup();
      socket.end();
      return;
    }
    if (opcode === 0x09) {
      sendFrame(socket, 0x0a, payload);
      return;
    }
    if (opcode === 0x01) {
      let msg;
      try {
        msg = JSON.parse(payload.toString('utf8'));
      } catch {
        sendJson(socket, { type: 'error', code: 'INVALID_CODE' });
        return;
      }
      if (msg.type === 'ping') {
        sendJson(socket, { type: 'pong' });
        return;
      }
      if (msg.type === 'leave') {
        cleanup();
        socket.end();
        return;
      }
      if (msg.type === 'create') {
        if (Number(msg.proto_version) !== PROTO_VERSION) {
          sendJson(socket, { type: 'error', code: 'VERSION_MISMATCH' });
          return;
        }
        if (roomCode) return;
        if (rooms.size >= MAX_ROOMS) {
          sendJson(socket, { type: 'error', code: 'RATE_LIMIT' });
          return;
        }
        const code = makeCode();
        const plat = sanitizePlatform(msg.platform);
        const pname = String(msg.player_name || 'CONTRACTOR').trim().slice(0, 16) || 'CONTRACTOR';
        const peers = new Map();
        peers.set(1, { socket, platform: plat, playerName: pname });
        rooms.set(code, {
          maxPlayers: Math.max(2, Math.min(4, Number(msg.max_players || 4))),
          nextPeerId: 2,
          peers,
        });
        roomCode = code;
        myPeerId = 1;
        sendJson(socket, { type: 'created', code, peer_id: 1, platform: plat });
        return;
      }
      if (msg.type === 'join') {
        if (Number(msg.proto_version) !== PROTO_VERSION) {
          sendJson(socket, { type: 'error', code: 'VERSION_MISMATCH' });
          return;
        }
        if (roomCode) return;
        const cleanCode = String(msg.code || '').trim().toUpperCase();
        if (!/^[A-Z0-9]{4,6}$/.test(cleanCode)) {
          sendJson(socket, { type: 'error', code: 'INVALID_CODE' });
          return;
        }
        const room = rooms.get(cleanCode);
        if (!room) {
          sendJson(socket, { type: 'error', code: 'ROOM_NOT_FOUND' });
          return;
        }
        if (room.peers.size >= room.maxPlayers) {
          sendJson(socket, { type: 'error', code: 'ROOM_FULL' });
          return;
        }
        const plat = sanitizePlatform(msg.platform);
        const pname = String(msg.player_name || 'CONTRACTOR').trim().slice(0, 16) || 'CONTRACTOR';
        const assigned = room.nextPeerId++;
        const existing = [];
        for (const [pid, ph] of room.peers.entries()) {
          existing.push({ peer_id: pid, platform: ph.platform, player_name: ph.playerName });
          sendJson(ph.socket, { type: 'peer_connected', peer_id: assigned, platform: plat, player_name: pname });
        }
        room.peers.set(assigned, { socket, platform: plat, playerName: pname });
        roomCode = cleanCode;
        myPeerId = assigned;
        sendJson(socket, { type: 'joined', code: cleanCode, peer_id: assigned, peers: existing });
        return;
      }
    } else if (opcode === 0x02) {
      if (!roomCode || myPeerId <= 0 || payload.length < 4 || payload.length > MAX_PACKET_BYTES) return;
      const room = rooms.get(roomCode);
      if (!room) return;
      const target = payload.readInt32LE(0);
      const out = Buffer.allocUnsafe(payload.length);
      out.writeInt32LE(myPeerId, 0);
      payload.copy(out, 4, 4);
      if (target === 0) {
        for (const [pid, ph] of room.peers.entries()) {
          if (pid !== myPeerId) sendFrame(ph.socket, 0x02, out);
        }
      } else if (target > 0) {
        if (target !== myPeerId) {
          const ph = room.peers.get(target);
          if (ph) sendFrame(ph.socket, 0x02, out);
        }
      } else {
        const excl = Math.abs(target);
        for (const [pid, ph] of room.peers.entries()) {
          if (pid !== myPeerId && pid !== excl) sendFrame(ph.socket, 0x02, out);
        }
      }
    }
  }

  socket.on('data', (chunk) => {
    buf = Buffer.concat([buf, chunk]);
    while (buf.length >= 2) {
      const opcode = buf[0] & 0x0f;
      const masked = (buf[1] & 0x80) !== 0;
      let len = buf[1] & 0x7f;
      let offset = 2;
      if (len === 126) {
        if (buf.length < 4) return;
        len = buf.readUInt16BE(2);
        offset = 4;
      } else if (len === 127) {
        if (buf.length < 10) return;
        len = Number(buf.readBigUInt64BE(2));
        offset = 10;
      }
      const maskLen = masked ? 4 : 0;
      if (buf.length < offset + maskLen + len) return;
      let payload = Buffer.from(buf.subarray(offset + maskLen, offset + maskLen + len));
      if (masked) {
        const mask = buf.subarray(offset, offset + 4);
        for (let i = 0; i < payload.length; i++) payload[i] ^= mask[i & 3];
      }
      buf = buf.subarray(offset + maskLen + len);
      handleMessage(opcode, payload);
    }
  });

  socket.on('close', cleanup);
  socket.on('error', cleanup);
});

server.listen(PORT, '127.0.0.1', () => {
  console.log(`LOCAL_RELAY_READY port=${PORT}`);
});
