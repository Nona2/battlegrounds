extends Node2D
## Root of a match. Owns the Sim and decides when it ticks (60 times a second, the physics rate):
##   - offline (vs CPU / local 2P): one tick per physics frame from local controls (and the Bot);
##   - online: a RollbackSession ticks it (and rolls it back) from both players' inputs.
## Online, the local player uses either set of keyboard controls; their slot is the connection's
## local_player (host P1, guest P2). The colour select screen is part of the Sim, so it is
## played over the same rollback link as the duel.

const MENU_SCENE := "res://scenes/menu.tscn"
## How often (frames) the latest final-state checksum is sent to the other player online.
const CHECKSUM_INTERVAL := 30

@onready var _view: View = $View

var sim: Sim
var _conn: NetConnection
var _net: RollbackSession
var _remote_checksums := {}
var _desync_frame := -1
## vs CPU select screen: once P1 is ready, P1's controls pick the CPU's wizard (and colours). If P1
## readies the CPU with no colours, the CPU picks its own (`_cpu_auto`).
var _cpu_auto := false
## False until P1 has let go of every face button after readying, so the press that readied P1
## doesn't also ready the CPU on the same character straight away.
var _cpu_armed := false
var _prev_local := 0


func _ready() -> void:
	# Online, both players must have the same cards: leave out creatures saved only on this machine.
	Data.load_cards(GameConfig.mode != GameConfig.Mode.ONLINE)
	sim = Sim.new()
	preload("res://scripts/menu.gd").count_court()  # (Which courts get played on.)
	sim.s["bot_level"] = [Bot.HARD, GameConfig.cpu_level]  # The CPU (P2) plays at the level picked.
	# The play mode was picked on the title menu. Online it's P1's: both games open on the mode
	# screen and P1's game steps it there through the inputs (_mode_input), so both agree.
	if GameConfig.mode == GameConfig.Mode.ONLINE:
		sim.start_at_mode()
	else:
		sim.set_mode(maxi(GameConfig.play_mode, 0))
	InputReader.clear()
	_view.sim = sim
	_view.status_text = "Esc / Start: menu"
	if GameConfig.mode == GameConfig.Mode.ONLINE and GameConfig.net != null:
		_conn = GameConfig.net
		_view.local_player = _conn.local_player
		_net = RollbackSession.new(sim, _conn, _conn.local_player)
	elif GameConfig.mode == GameConfig.Mode.SOLO:
		_view.local_player = 0
		_view.cpu_player = 1
	var touch_script := preload("res://scripts/touch_pad.gd")
	if touch_script.wanted():
		# A phone or tablet: an on-screen stick and buttons, on top of everything.
		var layer := CanvasLayer.new()
		layer.layer = 50
		add_child(layer)
		var pad: Control = touch_script.new()
		pad.sim = sim
		pad.on_menu = func(): _leave_to_menu("")
		layer.add_child(pad)
		_view.touch_menu = true  # The spell menu at the bottom right, to tap.


## Esc, or Start / Back on a pad. Not ui_cancel: that includes the pad's B button, which is block.
func _unhandled_input(event: InputEvent) -> void:
	var key: bool = event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE
	var pad: bool = event is InputEventJoypadButton and event.pressed and event.button_index in [JOY_BUTTON_START, JOY_BUTTON_BACK]
	if key or pad:
		_leave_to_menu("")


func _physics_process(_delta: float) -> void:
	if _net:
		_online_frame()
		return
	var inputs := PackedInt32Array([0, 0])
	if GameConfig.mode == GameConfig.Mode.SOLO:
		var local := InputReader.read(["p1_", "p2_"])
		if sim.s["phase"] == Sim.PH_MODE:
			inputs = PackedInt32Array([local, 0])
		elif sim.s["phase"] == Sim.PH_SELECT:
			inputs = _solo_select(local)
			_view.cpu_auto = _cpu_auto
		else:
			_cpu_auto = false
			inputs[0] = local
			inputs[1] = Bot.input(sim, 1)
		_prev_local = local
	else:
		inputs[0] = InputReader.read(["p1_"])
		inputs[1] = InputReader.read(["p2_"])
	sim.input_history[sim.world_frame] = inputs
	sim.input_history.erase(sim.world_frame - 600)
	sim.tick()


## The vs CPU select screen: P1 picks their wizard, then (once ready) the CPU's. Y on the CPU's
## panel goes back to P1's.
func _solo_select(local: int) -> PackedInt32Array:
	var me: Dictionary = sim.s["sel"][0]
	var cpu: Dictionary = sim.s["sel"][1]
	if not me["ready"]:
		_cpu_auto = false
		_cpu_armed = false
		return PackedInt32Array([local, 0])
	if cpu["ready"]:
		return PackedInt32Array([0, 0])
	var face := InputBits.BTN_X | InputBits.BTN_A | InputBits.BTN_B | InputBits.BTN_Y
	if not _cpu_armed:
		_cpu_armed = local & face == 0
		return PackedInt32Array([0, 0])
	if _cpu_auto:
		return PackedInt32Array([0, Bot.input(sim, 1)])
	if InputBits.just_pressed(local, _prev_local, InputBits.BTN_Y):
		return PackedInt32Array([InputBits.BTN_X, 0])  # Un-ready P1: back to their panel.
	if InputBits.just_pressed(local, _prev_local, InputBits.BTN_X) and cpu["colors"] == 0:
		_cpu_auto = true  # No colours chosen: the CPU picks its own.
		return PackedInt32Array([0, 0])
	return PackedInt32Array([0, local])


func _online_frame() -> void:
	_conn.poll()
	if not _conn.is_connected_to_peer():
		_leave_to_menu(_conn.status)
		return
	var local := InputReader.read(["p1_", "p2_"])
	if sim.s["phase"] == Sim.PH_MODE:
		local = _mode_input()
	_net.update(local)
	_exchange_checksums()
	if Engine.get_physics_frames() % 15 == 0:
		var link := "Room %s" % _conn.room_code if not _conn.room_code.is_empty() else "Direct"
		_view.status_text = "Online · You are P%d · %s · rollbacks %d · waits %d%s     Esc / Start: leave" % [
			_conn.local_player + 1, link, _net.rollbacks, _net.stalls,
			"" if _desync_frame < 0 else " · DESYNC at frame %d" % _desync_frame]
	# The Sim keeps every input; online only the last few hundred frames can matter.
	sim.input_history.erase(sim.world_frame - 600)


## Online, on the mode screen: P1's game presses right until the mode picked on its title menu is
## shown, then X (every other frame, so each is a fresh press); P2's sends nothing.
var _mode_tick := 0


func _mode_input() -> int:
	_mode_tick += 1
	if _conn.local_player != 0 or _mode_tick % 2 == 0:
		return 0
	if sim.s["mode"] != maxi(GameConfig.play_mode, 0):
		return InputBits.RIGHT
	return InputBits.BTN_X


## Sends our latest final-state checksum now and then and compares the other player's with ours.
func _exchange_checksums() -> void:
	for msg in _conn.control_inbox:
		if msg.has("cs") and msg.has("f"):
			_remote_checksums[int(msg["f"])] = int(msg["cs"])
	_conn.control_inbox.clear()
	if sim.world_frame % CHECKSUM_INTERVAL == 0 and not _net.checksums.is_empty():
		var latest: int = _net.checksums.keys().max()
		_conn.send_control({"f": latest, "cs": _net.checksums[latest]})
	for f in _remote_checksums.keys():
		if _net.checksums.has(f):
			if _net.checksums[f] != _remote_checksums[f] and _desync_frame < 0:
				_desync_frame = f
				push_error("Online desync: state checksums differ at frame %d." % f)
			_remote_checksums.erase(f)
	# Checksums the other side will never ask about again.
	for f in _net.checksums.keys():
		if f < sim.world_frame - 600:
			_net.checksums.erase(f)


func _leave_to_menu(message: String) -> void:
	if _conn:
		_conn.close()
		_conn = null
		_net = null
	GameConfig.net = null
	GameConfig.online_message = message
	get_tree().change_scene_to_file(MENU_SCENE)
