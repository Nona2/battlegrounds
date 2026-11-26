// Starward signaling server: pairs two players by room code and relays their WebRTC
// connection setup (offer / answer / ICE candidates). Game traffic never goes through here;
// once the WebRTC data channel is open the players talk directly.
//
// No dependencies (a minimal WebSocket implementation is included), so it runs anywhere Node runs:
//   node tools/signaling/server.js            (listens on port 9080, or $PORT)
//
// Protocol (JSON text messages):
//   client -> server  {"type":"host"}                     server -> host   {"type":"hosted","code":"ABCD"}
//   client -> server  {"type":"join","code":"ABCD"}       server -> guest  {"type":"joined","code":"ABCD"}
//                                                          server -> host   {"type":"peer_joined"}
//   client -> server  {"type":"signal","data":{...}}      server -> other  {"type":"signal","data":{...}}
//   server -> client  {"type":"error","message":"..."}    server -> other  {"type":"peer_left"}

"use strict";
const http = require("http");
const crypto = require("crypto");

const PORT = Number(process.env.PORT) || 9080;
const WS_GUID = "258EAFA5-E914-47DA-95CA-C5AB0DC85B11";
const CODE_LETTERS = "ABCDEFGHJKLMNPQRSTUVWXYZ"; // No I or O (look like 1 / 0).
const rooms = new Map(); // code -> { host: Client, guest: Client | null }

const server = http.createServer((req, res) => {
  res.writeHead(200, { "Content-Type": "text/plain" });
  res.end("Starward signaling server: " + rooms.size + " room(s)\n");
});

server.on("upgrade", (req, socket) => {
  const key = req.headers["sec-websocket-key"];
  if (!key || (req.headers.upgrade || "").toLowerCase() !== "websocket") {
    socket.destroy();
    return;
  }
  const accept = crypto.createHash("sha1").update(key + WS_GUID).digest("base64");
  socket.write(
    "HTTP/1.1 101 Switching Protocols\r\n" +
      "Upgrade: websocket\r\nConnection: Upgrade\r\n" +
      "Sec-WebSocket-Accept: " + accept + "\r\n\r\n"
  );
  new Client(socket);
});

class Client {
  constructor(socket) {
    this.socket = socket;
    this.buffer = Buffer.alloc(0);
    this.room = null; // code
    socket.setNoDelay(true);
    socket.on("data", (data) => this.onData(data));
    socket.on("close", () => this.onClose());
    socket.on("error", () => {});
  }

  onData(data) {
    this.buffer = Buffer.concat([this.buffer, data]);
    for (;;) {
      const frame = parseFrame(this.buffer);
      if (!frame) return;
      this.buffer = this.buffer.subarray(frame.length);
      if (frame.opcode === 0x8) {
        this.socket.end(encodeFrame(0x8, Buffer.alloc(0)));
        return;
      }
      if (frame.opcode === 0x9) {
        this.socket.write(encodeFrame(0xA, frame.payload)); // Ping -> pong.
        continue;
      }
      if (frame.opcode === 0x1 || frame.opcode === 0x2) {
        let msg;
        try {
          msg = JSON.parse(frame.payload.toString("utf8"));
        } catch (e) {
          this.send({ type: "error", message: "Bad message" });
          continue;
        }
        this.onMessage(msg);
      }
    }
  }

  onMessage(msg) {
    if (msg.type === "host") {
      this.leave();
      let code;
      do {
        code = "";
        for (let i = 0; i < 4; i++) code += CODE_LETTERS[crypto.randomInt(CODE_LETTERS.length)];
      } while (rooms.has(code));
      rooms.set(code, { host: this, guest: null });
      this.room = code;
      this.send({ type: "hosted", code });
      log("room " + code + " hosted");
    } else if (msg.type === "join") {
      this.leave();
      const code = String(msg.code || "").trim().toUpperCase();
      const room = rooms.get(code);
      if (!room) return this.send({ type: "error", message: "No room with code " + code });
      if (room.guest) return this.send({ type: "error", message: "Room " + code + " is full" });
      room.guest = this;
      this.room = code;
      this.send({ type: "joined", code });
      room.host.send({ type: "peer_joined" });
      log("room " + code + " joined");
    } else if (msg.type === "signal") {
      const other = this.other();
      if (other) other.send({ type: "signal", data: msg.data });
    }
  }

  other() {
    const room = this.room && rooms.get(this.room);
    if (!room) return null;
    return room.host === this ? room.guest : room.host;
  }

  leave() {
    if (!this.room) return;
    const other = this.other();
    if (other) {
      other.send({ type: "peer_left" });
      other.room = null;
    }
    rooms.delete(this.room);
    log("room " + this.room + " closed");
    this.room = null;
  }

  onClose() {
    this.leave();
  }

  send(obj) {
    if (!this.socket.destroyed) this.socket.write(encodeFrame(0x1, Buffer.from(JSON.stringify(obj))));
  }
}

// Parses one complete frame from the start of buf, or returns null if it isn't all there yet.
function parseFrame(buf) {
  if (buf.length < 2) return null;
  const opcode = buf[0] & 0x0f;
  const masked = (buf[1] & 0x80) !== 0;
  let len = buf[1] & 0x7f;
  let offset = 2;
  if (len === 126) {
    if (buf.length < 4) return null;
    len = buf.readUInt16BE(2);
    offset = 4;
  } else if (len === 127) {
    if (buf.length < 10) return null;
    len = Number(buf.readBigUInt64BE(2));
    offset = 10;
  }
  let mask = null;
  if (masked) {
    if (buf.length < offset + 4) return null;
    mask = buf.subarray(offset, offset + 4);
    offset += 4;
  }
  if (buf.length < offset + len) return null;
  const payload = Buffer.from(buf.subarray(offset, offset + len));
  if (mask) for (let i = 0; i < payload.length; i++) payload[i] ^= mask[i & 3];
  return { opcode, payload, length: offset + len };
}

function encodeFrame(opcode, payload) {
  let header;
  if (payload.length < 126) {
    header = Buffer.from([0x80 | opcode, payload.length]);
  } else if (payload.length < 65536) {
    header = Buffer.alloc(4);
    header[0] = 0x80 | opcode;
    header[1] = 126;
    header.writeUInt16BE(payload.length, 2);
  } else {
    header = Buffer.alloc(10);
    header[0] = 0x80 | opcode;
    header[1] = 127;
    header.writeBigUInt64BE(BigInt(payload.length), 2);
  }
  return Buffer.concat([header, payload]);
}

function log(text) {
  console.log(new Date().toISOString().slice(11, 19) + " " + text);
}

server.listen(PORT, () => log("Starward signaling server on port " + PORT));
