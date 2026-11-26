class_name ConnectCode
## Compact copy & paste codes for connecting without a server.
##
## A WebRTC connection description (SDP) is mostly boilerplate that every browser writes the same
## way for a data channel. A code carries only what differs between connections:
##   kind (invite / reply), DTLS setup role, ICE username + password, the DTLS certificate
##   fingerprint (sha-256), and the network candidates (type, IPv4 address or mDNS name, port)
## packed as bytes, then base64url. The other side rebuilds a standard data-channel SDP from these.
## Typical size: about 120-130 characters.

const PREFIX := "BG1-"
const VERSION := 2
const SETUPS := ["actpass", "active", "passive"]
const TYPES := ["host", "srflx", "prflx", "relay"]
const PRIORITIES := [2122260223, 1686052607, 1845501695, 41885439]
const ADDR_IPV4 := 0
const ADDR_MDNS := 2


## Packs a local description and its candidate strings. Returns "" if the SDP is missing a field.
static func encode(type: String, sdp: String, candidates: Array) -> String:
	var ufrag := _sdp_value(sdp, "a=ice-ufrag:")
	var pwd := _sdp_value(sdp, "a=ice-pwd:")
	var fingerprint := _sdp_value(sdp, "a=fingerprint:")
	var setup := maxi(SETUPS.find(_sdp_value(sdp, "a=setup:")), 0)
	if ufrag.is_empty() or pwd.is_empty() or not fingerprint.to_lower().begins_with("sha-256 "):
		return ""
	var out := PackedByteArray([VERSION, 0 if type == "offer" else 1, setup])
	_put_string(out, ufrag)
	_put_string(out, pwd)
	var hex_bytes := fingerprint.substr(8).strip_edges().split(":")
	if hex_bytes.size() != 32:
		return ""
	for hx in hex_bytes:
		out.append(hx.hex_to_int())
	var packed: Array[PackedByteArray] = []
	for c in candidates:
		var p := _pack_candidate(str(c[2]) if c is Array else str(c))
		if not p.is_empty():
			packed.append(p)
	out.append(mini(packed.size(), 255))
	for i in mini(packed.size(), 255):
		out.append_array(packed[i])
	return PREFIX + Marshalls.raw_to_base64(out).replace("+", "-").replace("/", "_").replace("=", "")


## Unpacks a code into {"t": "o"/"a", "s": rebuilt SDP, "c": [[media, index, candidate], ...]},
## or {"error": "..."} if it isn't a valid code.
static func decode(code: String) -> Dictionary:
	var text := ""
	for ch in code:
		if ch != " " and ch != "\n" and ch != "\r" and ch != "\t":
			text += ch
	if not text.begins_with(PREFIX):
		return {"error": "That doesn't look like a Battlegrounds code."}
	var b64 := text.substr(PREFIX.length()).replace("-", "+").replace("_", "/")
	while b64.length() % 4 != 0:
		b64 += "="
	var raw := Marshalls.base64_to_raw(b64)
	var r := {"i": 0, "raw": raw, "bad": false}
	var damaged := {"error": "That code is damaged or incomplete. Copy the whole code and try again."}
	if raw.size() < 3 or raw[0] != VERSION:
		return damaged
	var kind := raw[1]
	var setup: String = SETUPS[clampi(raw[2], 0, 2)]
	r["i"] = 3
	var ufrag := _get_string(r)
	var pwd := _get_string(r)
	var fp_parts := PackedStringArray()
	for b in _get_bytes(r, 32):
		fp_parts.append("%02X" % b)
	var count := _get_byte(r)
	var candidates := []
	for n in count:
		var flags := _get_byte(r)
		var type_index := flags & 3
		var addr_kind := (flags >> 2) & 3
		var address := ""
		if addr_kind == ADDR_IPV4:
			var b := _get_bytes(r, 4)
			address = "%d.%d.%d.%d" % [b[0], b[1], b[2], b[3]] if b.size() == 4 else ""
		elif addr_kind == ADDR_MDNS:
			var h := _get_bytes(r, 16).hex_encode()
			address = "%s-%s-%s-%s-%s.local" % [h.substr(0, 8), h.substr(8, 4), h.substr(12, 4), h.substr(16, 4), h.substr(20, 12)]
		var port_bytes := _get_bytes(r, 2)
		if r["bad"]:
			break
		var port := (port_bytes[0] << 8) | port_bytes[1]
		var line := "candidate:%d 1 udp %d %s %d typ %s" % [n + 1, PRIORITIES[type_index] - n, address, port, TYPES[type_index]]
		if type_index != 0:
			line += " raddr 0.0.0.0 rport 0"
		candidates.append(["0", 0, line + " generation 0"])
	if r["bad"] or ufrag.is_empty() or pwd.is_empty() or kind > 1:
		return damaged
	var sdp := "\r\n".join(PackedStringArray([
		"v=0",
		"o=- %d 2 IN IP4 127.0.0.1" % (absi(ufrag.hash()) + 1),
		"s=-",
		"t=0 0",
		"a=group:BUNDLE 0",
		"a=msid-semantic: WMS",
		"m=application 9 UDP/DTLS/SCTP webrtc-datachannel",
		"c=IN IP4 0.0.0.0",
		"a=ice-ufrag:" + ufrag,
		"a=ice-pwd:" + pwd,
		"a=ice-options:trickle",
		"a=fingerprint:sha-256 " + ":".join(fp_parts),
		"a=setup:" + setup,
		"a=mid:0",
		"a=sctp-port:5000",
		"a=max-message-size:262144",
	])) + "\r\n"
	return {"t": "o" if kind == 0 else "a", "s": sdp, "c": candidates}


## "candidate:F C udp PRIO ADDR PORT typ TYPE ..." -> [flags, address..., port_hi, port_lo], or
## empty for candidates we don't carry (not UDP component 1, IPv6, unknown type).
static func _pack_candidate(candidate: String) -> PackedByteArray:
	var s := candidate.strip_edges().trim_prefix("a=").trim_prefix("candidate:")
	var t := s.split(" ", false)
	if t.size() < 8 or t[1] != "1" or t[2].to_lower() != "udp" or t[6] != "typ":
		return PackedByteArray()
	var type_index := TYPES.find(t[7])
	var address: String = t[4]
	var port := int(t[5])
	if type_index < 0 or port <= 0 or port > 65535:
		return PackedByteArray()
	var out := PackedByteArray()
	if address.ends_with(".local"):
		var h := address.trim_suffix(".local").replace("-", "")
		if h.length() != 32 or not h.is_valid_hex_number():
			return PackedByteArray()
		out.append(type_index | (ADDR_MDNS << 2))
		for i in 16:
			out.append(h.substr(i * 2, 2).hex_to_int())
	else:
		var parts := address.split(".")
		if parts.size() != 4:
			return PackedByteArray()  # IPv6 isn't carried.
		out.append(type_index | (ADDR_IPV4 << 2))
		for p in parts:
			out.append(int(p))
	out.append(port >> 8)
	out.append(port & 255)
	return out


static func _sdp_value(sdp: String, key: String) -> String:
	for line in sdp.split("\n"):
		var l := line.strip_edges()
		if l.begins_with(key):
			return l.substr(key.length()).strip_edges()
	return ""


static func _put_string(out: PackedByteArray, s: String) -> void:
	var b := s.to_ascii_buffer()
	out.append(b.size())
	out.append_array(b)


static func _get_byte(r: Dictionary) -> int:
	var raw: PackedByteArray = r["raw"]
	if r["i"] >= raw.size():
		r["bad"] = true
		return 0
	r["i"] += 1
	return raw[r["i"] - 1]


static func _get_bytes(r: Dictionary, n: int) -> PackedByteArray:
	var raw: PackedByteArray = r["raw"]
	if r["i"] + n > raw.size():
		r["bad"] = true
		return PackedByteArray()
	var b := raw.slice(r["i"], r["i"] + n)
	r["i"] += n
	return b


static func _get_string(r: Dictionary) -> String:
	var n := _get_byte(r)
	return _get_bytes(r, n).get_string_from_ascii()
