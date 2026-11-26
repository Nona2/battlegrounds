class_name LoopbackTransport
extends RefCounted
## Test transport: one end of an in-memory link between two RollbackSessions, with simulated
## latency, jitter and packet loss. All "randomness" is an integer hash of the packet number,
## so a failing test reproduces exactly. The test advances `now` (in frames) on both ends.

var other: LoopbackTransport
## Frames before a packet arrives, plus 0..jitter extra.
var latency := 4
var jitter := 2
var loss_percent := 10
var now := 0
var sent := 0
var dropped := 0

var _queue := []  # [deliver_at, sequence, packet]
var _salt := 0


static func link(a: LoopbackTransport, b: LoopbackTransport) -> void:
	a.other = b
	b.other = a
	a._salt = 1
	b._salt = 2


func send(packet: Dictionary) -> void:
	sent += 1
	var h := FMath.hash2(sent, 977 + _salt)
	if h % 100 < loss_percent:
		dropped += 1
		return
	var at := now + latency + (h >> 8) % (jitter + 1)
	other._queue.append([at, sent, packet.duplicate(true)])


func receive() -> Array:
	var ready := []
	var keep := []
	for item in _queue:
		if item[0] <= now:
			ready.append(item)
		else:
			keep.append(item)
	_queue = keep
	ready.sort_custom(func(x, y): return x[0] < y[0] or (x[0] == y[0] and x[1] < y[1]))
	var packets := []
	for item in ready:
		packets.append(item[2])
	return packets
