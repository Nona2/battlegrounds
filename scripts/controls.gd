extends Node
## Autoload: sets up the input actions at startup (kept in code rather than project.godot).
## The layout follows the original game's pad: LB attack, RB shield (block), the face buttons run
## the spell menu (X sorceries, A creatures, B enchantments, Y back), LT / RT flip a category's
## pages, and clicking the left stick dodges.
## Keyboard P1: WASD move, U attack, O shield, Space dodge, Q / E pages, and a face-button diamond
##   on I (Y) / J (X) / K (A) / L (B).
## Keyboard P2: arrows move, Numpad 7 attack, Numpad 9 shield, Numpad 0 dodge, Numpad 1 / 3 pages,
##   and the diamond on Numpad 8 (Y) / 4 (X) / 5 (A) / 6 (B).

const KEYS := {
	"p1_up": [KEY_W], "p1_down": [KEY_S], "p1_left": [KEY_A], "p1_right": [KEY_D],
	"p1_attack": [KEY_U], "p1_block": [KEY_O], "p1_dodge": [KEY_SPACE],
	"p1_x": [KEY_J], "p1_a": [KEY_K], "p1_b": [KEY_L], "p1_y": [KEY_I],
	"p1_pgl": [KEY_Q], "p1_pgr": [KEY_E],
	"p2_up": [KEY_UP], "p2_down": [KEY_DOWN], "p2_left": [KEY_LEFT], "p2_right": [KEY_RIGHT],
	"p2_attack": [KEY_KP_7], "p2_block": [KEY_KP_9], "p2_dodge": [KEY_KP_0],
	"p2_x": [KEY_KP_4], "p2_a": [KEY_KP_5, KEY_KP_2], "p2_b": [KEY_KP_6], "p2_y": [KEY_KP_8],
	"p2_pgl": [KEY_KP_1], "p2_pgr": [KEY_KP_3],
}
const PAD_BUTTONS := {
	"up": [JOY_BUTTON_DPAD_UP], "down": [JOY_BUTTON_DPAD_DOWN],
	"left": [JOY_BUTTON_DPAD_LEFT], "right": [JOY_BUTTON_DPAD_RIGHT],
	"attack": [JOY_BUTTON_LEFT_SHOULDER], "block": [JOY_BUTTON_RIGHT_SHOULDER], "dodge": [JOY_BUTTON_LEFT_STICK],
	"x": [JOY_BUTTON_X], "a": [JOY_BUTTON_A], "b": [JOY_BUTTON_B], "y": [JOY_BUTTON_Y],
	"pgl": [], "pgr": [],
}
const PAD_AXES := {
	"up": [JOY_AXIS_LEFT_Y, -1.0], "down": [JOY_AXIS_LEFT_Y, 1.0],
	"left": [JOY_AXIS_LEFT_X, -1.0], "right": [JOY_AXIS_LEFT_X, 1.0],
	"pgl": [JOY_AXIS_TRIGGER_LEFT, 1.0], "pgr": [JOY_AXIS_TRIGGER_RIGHT, 1.0],
}


func _input(event: InputEvent) -> void:
	# Only buttons and keys are taps; a stick is polled (latching it would queue a press for
	# every motion event and replay them after the stick is let go).
	if event is InputEventJoypadMotion or event.is_echo() or not event.is_pressed():
		return
	for action in KEYS:
		if event.is_action_pressed(action):
			InputReader.latch(action)


func _init() -> void:
	# The card list: built-in cards plus Creature Workshop creatures.
	Data.load_cards()
	for action in KEYS:
		if not InputMap.has_action(action):
			InputMap.add_action(action, 0.4)
		for key in KEYS[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)
		var player: int = 0 if action.begins_with("p1_") else 1
		var what: String = action.substr(3)
		for button in PAD_BUTTONS[what]:
			var ev := InputEventJoypadButton.new()
			ev.device = player
			ev.button_index = button
			InputMap.action_add_event(action, ev)
		if PAD_AXES.has(what):
			var ev := InputEventJoypadMotion.new()
			ev.device = player
			ev.axis = PAD_AXES[what][0]
			ev.axis_value = PAD_AXES[what][1]
			InputMap.action_add_event(action, ev)
