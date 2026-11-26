class_name NetConnection
extends RefCounted
## One player's online connection. Two ways to set it up:
##   - Room code: signaling over a WebSocket (tools/signaling/server.js): host() / join().
##   - Copy & paste, no server: create_invite() -> the host sends local_code (an invite) to the
##     friend; the friend calls accept_invite(invite) and sends back their local_code (a reply);
##     the host calls accept_reply(reply). Each code carries one side's WebRTC description and
##     network candidates, compressed.
## Either way it ends in two WebRTC data channels straight to the other player:
##   "inputs"  - unordered, no retransmits (fast; RollbackSession re-sends recent inputs anyway)
##   "control" - reliable and ordered (desync checksums and other match messages)
## It is also RollbackSession's transport: send(packet) / receive().
## Call poll() every frame, wherever the game currently is (menu or match).
##
## WebRTC is built into Godot's web export. Desktop / editor builds need the webrtc-native
## plugin; without it, hosting or joining fails with a message saying so.

enum State { IDLE, SIGNALING, WAITING, NEGOTIATING, GATHERING, CODE_READY, CONNECTED, FAILED, CLOSED }

const ICE_SERVERS := [{"urls": ["stun:stun.l.google.com:19302", "stun:stun1.l.google.com:19302"]}]
## Gathering network candidates for a code: stop once none arrived for QUIET_MS (after at least
## MIN_MS), or at MAX_MS. Long enough for the public address lookup (STUN) to come back.
const GATHER_QUIET_MS := 800
const GATHER_MIN_MS := 1500
const GATHER_MAX_MS := 5000

var state := State.IDLE
## Human-readable progress / error, for the menu.
var status := ""
var room_code := ""
var is_host := false
## 0 for the host (P1), 1 for the guest (P2).
var local_player := 0
## Control messages received from the other player (Dictionaries), oldest first.
var control_inbox: Array = []
## Copy & paste mode: the code to give the other player (invite for the host, reply for the guest).
var local_code := ""

var _ws := WebSocketPeer.new()
var _rtc: WebRTCPeerConnection
var _inputs: WebRTCDataChannel
var _control: WebRTCDataChannel
var _first_message := {}
var _manual := false
var _gather_start_ms := 0
var _last_candidate_ms := 0
var _local_sdp_type := ""
var _local_sdp := ""
var _candidates: Array = []


func host(url: String) -> void:
	is_host = true
	local_player = 0
	_open_signaling(url, {"type": "host"})


func join(url: String, code: String) -> void:
	is_host = false
	local_player = 1
	_open_signaling(url, {"type": "join", "code": code.strip_edges().to_upper()})


## Copy & paste, host side: prepare an invite code (ready when state becomes CODE_READY).
func create_invite() -> void:
	is_host = true
	local_player = 0
	_manual = true
	if _start_rtc():
		_begin_gathering("Preparing your invite...")
		_rtc.create_offer()


## Copy & paste, guest side: use the host's invite and prepare a reply code.
func accept_invite(code: String) -> void:
	is_host = false
	local_player = 1
	_manual = true
	var invite := _decode(code, "offer")
	if invite.is_empty():
		return
	if _start_rtc():
		_begin_gathering("Preparing your reply...")
		_rtc.set_remote_description("offer", invite["s"])  # The answer is created automatically.
		_add_candidates(invite["c"])


## Copy & paste, host side: use the friend's reply to finish connecting. Returns false (and keeps
## waiting) if the pasted text isn't a valid reply.
func accept_reply(code: String) -> bool:
	var reply := _decode(code, "answer")
	if reply.is_empty():
		return false
	_rtc.set_remote_description("answer", reply["s"])
	_add_candidates(reply["c"])
	state = State.NEGOTIATING
	status = "Connecting..."
	return true


func close() -> void:
	_ws.close()
	if _rtc:
		_rtc.close()
	if state != State.FAILED:
		state = State.CLOSED


func poll() -> void:
	if _manual:
		_poll_manual()
	_ws.poll()
	var ws_state := _ws.get_ready_state()
	if ws_state == WebSocketPeer.STATE_OPEN:
		if not _first_message.is_empty():
			_send_json(_first_message)
			_first_message = {}
		while _ws.get_available_packet_count() > 0:
			var msg = JSON.parse_string(_ws.get_packet().get_string_from_utf8())
			if msg is Dictionary:
				_on_signal(msg)
	elif ws_state == WebSocketPeer.STATE_CLOSED and not _manual and state in [State.SIGNALING, State.WAITING, State.NEGOTIATING]:
		_fail("Couldn't reach the server (%s)." % _ws.get_close_reason() if _ws.get_close_code() > 0 else "Couldn't reach the server.")
	if _rtc == null:
		return
	_rtc.poll()
	if state in [State.NEGOTIATING, State.CODE_READY] and _channels_open():
		# The players now talk directly. The signaling socket stays open (idle) until close():
		# closing it here would make the server tell the other player we left while they may
		# still be finishing their side of the connection.
		state = State.CONNECTED
		status = "Connected."
	if state == State.CONNECTED:
		var rtc_state := _rtc.get_connection_state()
		if not _channels_open() or rtc_state in [WebRTCPeerConnection.STATE_FAILED, WebRTCPeerConnection.STATE_CLOSED, WebRTCPeerConnection.STATE_DISCONNECTED]:
			_fail("The other player disconnected.")
			return
		while _control.get_available_packet_count() > 0:
			var msg = bytes_to_var(_control.get_packet())
			if msg is Dictionary:
				control_inbox.append(msg)


func is_connected_to_peer() -> bool:
	return state == State.CONNECTED


func send_control(message: Dictionary) -> void:
	if state == State.CONNECTED:
		_control.put_packet(var_to_bytes(message))


# --- RollbackSession transport ---

func send(packet: Dictionary) -> void:
	if state == State.CONNECTED:
		_inputs.put_packet(var_to_bytes(packet))


func receive() -> Array:
	var packets := []
	if _inputs == null:
		return packets
	while _inputs.get_available_packet_count() > 0:
		var packet = bytes_to_var(_inputs.get_packet())
		if packet is Dictionary and packet.has("from") and packet.has("inputs"):
			packets.append(packet)
	return packets


# --- Internals ---

func _open_signaling(url: String, first: Dictionary) -> void:
	state = State.SIGNALING
	# The free server sleeps when unused and can take up to a minute to wake.
	status = "Connecting to the server... (the first connection in a while can take up to a minute)"
	_first_message = first
	_ws.handshake_timeout = 90.0
	var err := _ws.connect_to_url(url)
	if err != OK:
		_fail("Couldn't connect to %s (%s)." % [url, error_string(err)])


func _on_signal(msg: Dictionary) -> void:
	match msg.get("type", ""):
		"hosted":
			room_code = msg.get("code", "")
			state = State.WAITING
			print("Battlegrounds room code: ", room_code)
			status = "Room code: %s. Waiting for the other player..." % room_code
		"joined":
			room_code = msg.get("code", "")
			status = "Joined room %s. Connecting..." % room_code
			_start_rtc()  # The host sends the offer.
		"peer_joined":
			status = "Player joined. Connecting..."
			if _start_rtc():
				_rtc.create_offer()
		"signal":
			_on_rtc_signal(msg.get("data", {}))
		"peer_left":
			# Once connected directly, a real disconnect shows up on the WebRTC connection itself.
			if state != State.CONNECTED and not _channels_open():
				_fail("The other player left.")
		"error":
			_fail(str(msg.get("message", "Server error.")))


func _start_rtc() -> bool:
	state = State.NEGOTIATING
	_rtc = WebRTCPeerConnection.new()
	var err := _rtc.initialize({"iceServers": ICE_SERVERS})
	if err != OK:
		_fail("WebRTC isn't available in this build. Online play needs the browser (web) build, or the webrtc-native plugin on desktop.")
		return false
	_rtc.session_description_created.connect(_on_session_description)
	_rtc.ice_candidate_created.connect(_on_ice_candidate)
	_inputs = _rtc.create_data_channel("inputs", {"negotiated": true, "id": 1, "ordered": false, "maxRetransmits": 0})
	_control = _rtc.create_data_channel("control", {"negotiated": true, "id": 2})
	if _inputs == null or _control == null:
		_fail("Couldn't open the data channels.")
		return false
	return true


func _on_session_description(type: String, sdp: String) -> void:
	_rtc.set_local_description(type, sdp)
	if _manual:
		_local_sdp_type = type
		_local_sdp = sdp
		_last_candidate_ms = Time.get_ticks_msec()
	else:
		_send_json({"type": "signal", "data": {"kind": type, "sdp": sdp}})


func _on_ice_candidate(media: String, index: int, candidate: String) -> void:
	if _manual:
		_candidates.append([media, index, candidate])
		_last_candidate_ms = Time.get_ticks_msec()
	else:
		_send_json({"type": "signal", "data": {"kind": "ice", "media": media, "index": index, "name": candidate}})


# --- Copy & paste codes ---

func _begin_gathering(message: String) -> void:
	state = State.GATHERING
	status = message
	_gather_start_ms = Time.get_ticks_msec()
	_last_candidate_ms = _gather_start_ms


## Once the description and candidates are in, packs them into local_code.
func _poll_manual() -> void:
	if state != State.GATHERING or _local_sdp.is_empty():
		return
	var now := Time.get_ticks_msec()
	var quiet := now - _last_candidate_ms >= GATHER_QUIET_MS and now - _gather_start_ms >= GATHER_MIN_MS
	if not (quiet or now - _gather_start_ms >= GATHER_MAX_MS):
		return
	local_code = ConnectCode.encode(_local_sdp_type, _local_sdp, _candidates)
	if local_code.is_empty():
		_fail("Couldn't make a connection code in this browser.")
		return
	print("Battlegrounds %s code: %s" % ["invite" if is_host else "reply", local_code])
	state = State.CODE_READY
	if is_host:
		status = "Invite ready. Copy it and send it to your friend, then paste their reply below."
	else:
		status = "Reply ready. Copy it and send it back to the host. The match starts once they paste it."


## Unpacks a pasted code (see ConnectCode), checking it is the expected kind ("offer" invite /
## "answer" reply). A bad invite fails the connection; a bad reply only sets status (the host can
## paste again).
func _decode(code: String, expect: String) -> Dictionary:
	var data := ConnectCode.decode(code)
	var problem: String = data.get("error", "")
	if problem.is_empty() and data["t"] != ("o" if expect == "offer" else "a"):
		var what := "an invite" if data["t"] == "o" else "a reply"
		var want := "an invite from the host" if expect == "offer" else "the reply from your friend"
		problem = "That is %s; paste %s." % [what, want]
	if problem.is_empty():
		return data
	if expect == "offer":
		_fail(problem)
	else:
		status = problem
	return {}


func _add_candidates(candidates: Array) -> void:
	for c in candidates:
		if c is Array and c.size() == 3:
			_rtc.add_ice_candidate(str(c[0]), int(c[1]), str(c[2]))


func _on_rtc_signal(data: Dictionary) -> void:
	if _rtc == null:
		return
	match data.get("kind", ""):
		"offer", "answer":
			_rtc.set_remote_description(data["kind"], data.get("sdp", ""))
		"ice":
			_rtc.add_ice_candidate(data.get("media", ""), int(data.get("index", 0)), data.get("name", ""))


func _channels_open() -> bool:
	return _inputs != null and _control != null \
		and _inputs.get_ready_state() == WebRTCDataChannel.STATE_OPEN \
		and _control.get_ready_state() == WebRTCDataChannel.STATE_OPEN


func _send_json(message: Dictionary) -> void:
	if _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_ws.send_text(JSON.stringify(message))


func _fail(reason: String) -> void:
	state = State.FAILED
	status = reason
	_ws.close()
	if _rtc:
		_rtc.close()
