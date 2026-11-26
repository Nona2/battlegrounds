class_name RollbackSession
extends RefCounted
## Delay-based rollback for one peer of a two-player match, wrapped around a Sim.
##
## Each display frame, update(local_input):
##   1. receives the remote player's inputs; if one differs from what was predicted for a frame
##      already simulated, rolls back to that frame (load_state) and resimulates to the present;
##   2. if the remote player is more than max_rollback frames behind, stalls (doesn't advance);
##   3. otherwise schedules the local input for frame + input_delay, sends the most recent local
##      inputs (redundantly, so lost packets don't matter), and simulates one frame, predicting the
##      remote input as "same as their last known input".
## Frames whose inputs are all final get a checksum of their state, for desync detection.
##
## The transport is duck-typed: send(packet: Dictionary) and receive() -> Array of packets.
## Packets are {"from": first_frame, "inputs": PackedInt32Array} (the sender's own inputs).

var world: Sim
var transport
## Which fighter this peer controls (0 = P1, 1 = P2).
var local_player := 0
var input_delay := 2
var max_rollback := 8
## How many of the latest local inputs every packet carries.
var redundancy := 8

## Next frame to simulate (always == world.world_frame after update()).
var frame := 0
## frame -> state checksum, for frames whose state can no longer change.
var checksums := {}
# Stats for tests / debug display.
var rollbacks := 0
var max_rollback_seen := 0
var stalls := 0

var _local_inputs := {}  # frame -> int
var _remote_inputs := {}  # frame -> int, real inputs received
var _remote_confirmed := -1  # every remote input up to this frame has arrived
var _predicted := {}  # frame -> remote input used the last time that frame was simulated
var _states := {}  # frame -> Sim.save_state() taken just before simulating that frame
var _checksummed := -1
var _rollback_from := -1


func _init(p_world: Sim, p_transport, p_local_player: int, p_input_delay := 2, p_max_rollback := 8) -> void:
	world = p_world
	transport = p_transport
	local_player = p_local_player
	input_delay = p_input_delay
	max_rollback = p_max_rollback
	frame = world.world_frame
	for f in input_delay:
		_local_inputs[frame + f] = 0  # Nothing pressed before the first delayed input lands.


## One display frame. Returns true if the simulation advanced (false while stalled).
func update(local_input: int) -> bool:
	_receive()
	if _rollback_from >= 0:
		_resimulate(_rollback_from)
		_rollback_from = -1
	if frame - (_remote_confirmed + 1) >= max_rollback:
		stalls += 1
		_send()
		return false
	_local_inputs[frame + input_delay] = local_input
	_send()
	_simulate(frame)
	frame += 1
	_update_checksums()
	_prune()
	return true


## The remote input to use for frame f: the real one if it has arrived, else a prediction.
func _remote_input_for(f: int) -> int:
	if _remote_inputs.has(f):
		return _remote_inputs[f]
	return _remote_inputs.get(_remote_confirmed, 0)


func _simulate(f: int) -> void:
	_states[f] = world.save_state()
	var remote := _remote_input_for(f)
	_predicted[f] = remote
	var inputs := PackedInt32Array([0, 0])
	inputs[local_player] = _local_inputs.get(f, 0)
	inputs[1 - local_player] = remote
	world.input_history[f] = inputs
	world.tick()


func _resimulate(from: int) -> void:
	world.load_state(_states[from])
	rollbacks += 1
	max_rollback_seen = maxi(max_rollback_seen, frame - from)
	for f in range(from, frame):
		_simulate(f)


func _receive() -> void:
	for packet in transport.receive():
		var start: int = packet["from"]
		var inputs: PackedInt32Array = packet["inputs"]
		for i in inputs.size():
			var f := start + i
			if _remote_inputs.has(f):
				continue
			_remote_inputs[f] = inputs[i]
			# Already simulated with a different guess: roll back to the earliest such frame.
			if f < frame and _predicted.has(f) and _predicted[f] != inputs[i]:
				_rollback_from = f if _rollback_from < 0 else mini(_rollback_from, f)
	while _remote_inputs.has(_remote_confirmed + 1):
		_remote_confirmed += 1


func _send() -> void:
	var newest := frame + input_delay
	if not _local_inputs.has(newest):
		newest -= 1
	var start := maxi(newest - redundancy + 1, 0)
	var inputs := PackedInt32Array()
	for f in range(start, newest + 1):
		inputs.append(_local_inputs.get(f, 0))
	transport.send({"from": start, "inputs": inputs})


## A state saved before frame f is final once every remote input before f is real.
func _update_checksums() -> void:
	var last_final := mini(_remote_confirmed + 1, frame - 1)
	for f in range(_checksummed + 1, last_final + 1):
		checksums[f] = state_checksum(_states[f])
		_checksummed = f


## Drops saved states / predictions that can no longer be needed for a rollback or checksum.
func _prune() -> void:
	var oldest := mini(_remote_confirmed + 1, _checksummed + 1)
	for f in _states.keys():
		if f < oldest:
			_states.erase(f)
			_predicted.erase(f)


static func state_checksum(state: Dictionary) -> int:
	return var_to_str(state).hash()
