class_name InputReader
## Reads local controls and packs them into an InputBits mask.
## Prefixes: "p1_" / "p2_" (see Controls). Online reads both sets, so either works.
## A press that starts and ends between two physics frames would be missed by polling alone, so
## Controls latches every press and read() adds them back, one press per frame (two quick taps
## of different buttons land on separate frames, in the order they were pressed).

const ACTIONS := {
	"left": InputBits.LEFT, "right": InputBits.RIGHT, "up": InputBits.UP, "down": InputBits.DOWN,
	"attack": InputBits.ATTACK, "block": InputBits.BLOCK, "dodge": InputBits.DODGE,
	"x": InputBits.BTN_X, "a": InputBits.BTN_A, "b": InputBits.BTN_B, "y": InputBits.BTN_Y,
	"pgl": InputBits.PAGE_L, "pgr": InputBits.PAGE_R,
}


static var _queued := {}  # prefix -> [bits of each press not yet read]
static var _last := {}  # prefix -> the queued bits read last frame
## What the on-screen touch controls hold down right now (player 1's; scripts/touch_pad.gd).
static var touch_held := 0


static func latch(action: String) -> void:
	var prefix := action.substr(0, 3)
	var q: Array = _queued.get_or_add(prefix, [])
	if q.size() < 8:
		q.append(ACTIONS[action.substr(3)])


static func clear() -> void:
	_queued.clear()
	_last.clear()


static func read(prefixes: Array) -> int:
	var mask := 0
	for prefix in prefixes:
		var q: Array = _queued.get(prefix, [])
		var from_queue := 0
		# A repeat of last frame's tap waits a frame, so it reads as a release and a new press.
		if not q.is_empty() and (q[0] & _last.get(prefix, 0)) == 0:
			from_queue = q.pop_front()
		_last[prefix] = from_queue
		mask |= from_queue
		for action in ACTIONS:
			if Input.is_action_pressed(prefix + action):
				mask |= ACTIONS[action]
	if "p1_" in prefixes:
		mask |= touch_held
	return InputBits.cancel_opposites(mask)
