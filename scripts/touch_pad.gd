extends Control
## On-screen controls for phones and tablets (only shown on a touchscreen). They play as player 1:
## held buttons go to InputReader.touch_held, and every press is latched like a key (so a quick tap
## is never missed).
##   - Always: a stick at the bottom left, and a Menu button at the top.
##   - In a duel: Attack and Guard on the right, and the spell menu itself (the View draws it at
##     the bottom right, View.TOUCH_MENU_CENTRE) is tapped directly: a type box opens it, a card
##     casts it, the top box goes back (or opens the Winds), the arrows beside it turn pages.
##   - Elsewhere (select screen): the pad's X / A / B / Y diamond and the page arrows, labelled.

## [action, centre, radius, label]. Actions are InputReader's (without the "p1_").
const FIGHT_BUTTONS := [
	["attack", Vector2(905, 372), 34, "Attack"],
	["block", Vector2(822, 372), 30, "Guard"],
	# The spell menu's other page (the pad's LT / RT): big, next to Guard.
	["pgl", Vector2(648, 380), 30, "< Page"],
	["pgr", Vector2(733, 380), 30, "Page >"],
]
const SELECT_BUTTONS := [
	["y", Vector2(860, 380), 30, "Y\nBack"],
	["x", Vector2(800, 440), 30, "X\nReady"],
	["b", Vector2(920, 440), 30, "B"],
	["a", Vector2(860, 500), 30, "A\nColour"],
	["pgl", Vector2(790, 318), 22, "<"],
	["pgr", Vector2(930, 318), 22, ">"],
]
const STICK := Vector2(110, 430)
const STICK_R := 70.0
const MENU_RECT := Rect2(440, 4, 80, 24)

## Set by the match: the Sim (to know the phase and the spell menu) and what Menu does.
var sim: Sim
var on_menu: Callable
## touch index -> action held by that finger ("" for the stick).
var _touches := {}
var _stick := Vector2.ZERO


static func wanted() -> bool:
	return DisplayServer.is_touchscreen_available()


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	queue_redraw()  # The duel / select switch and the spell menu's pages change on their own.


func _fighting() -> bool:
	return sim != null and sim.s["phase"] == Sim.PH_FIGHT


func _buttons() -> Array:
	return FIGHT_BUTTONS if _fighting() else SELECT_BUTTONS


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_press(event.index, event.position)
		else:
			_release(event.index)
	elif event is InputEventScreenDrag and _touches.get(event.index, "-") == "":
		_move_stick(event.position)


func _press(index: int, pos: Vector2) -> void:
	if MENU_RECT.has_point(pos):
		if on_menu.is_valid():
			on_menu.call()
		return
	if pos.distance_to(STICK) <= STICK_R * 1.7:
		_touches[index] = ""
		_move_stick(pos)
		return
	for b in _buttons():
		if pos.distance_to(b[1]) <= float(b[2]) * 1.25:
			_hold(index, str(b[0]))
			return
	if _fighting():
		var action := _menu_action(pos)
		if action != "":
			_hold(index, action)


func _hold(index: int, action: String) -> void:
	_touches[index] = action
	InputReader.latch("p1_" + action)
	_update()


## Which pad button a tap on the spell menu at pos means (the View's own layout), or "".
func _menu_action(pos: Vector2) -> String:
	var c := View.TOUCH_MENU_CENTRE
	var box := Vector2(View.BOX_W, View.BOX_H)
	for k in Data.SLOTS:
		if Rect2(c + View.DIAMOND[k] - box * 0.5, box).grow(4).has_point(pos):
			return ["x", "a", "b"][k]
	var top := Rect2(c + View.DIAMOND_Y - Vector2(View.BOX_W, 24) * 0.5, Vector2(View.BOX_W, 24))
	if top.grow(4).has_point(pos):
		return "y"
	# The page arrows either side of the top box (only drawn with more than one page).
	if Rect2(top.position - Vector2(70, 6), Vector2(66, 36)).has_point(pos):
		return "pgl"
	if Rect2(top.end - Vector2(-4, 30), Vector2(66, 36)).has_point(pos):
		return "pgr"
	return ""


func _release(index: int) -> void:
	if not _touches.has(index):
		return
	if _touches[index] == "":
		_stick = Vector2.ZERO
	_touches.erase(index)
	_update()


func _move_stick(pos: Vector2) -> void:
	_stick = (pos - STICK).limit_length(STICK_R)
	_update()


## The held bits: the stick's directions (8 ways) and every button a finger is on.
func _update() -> void:
	var held := 0
	var dead := STICK_R * 0.35
	if _stick.x < -dead:
		held |= InputBits.LEFT
	elif _stick.x > dead:
		held |= InputBits.RIGHT
	if _stick.y < -dead:
		held |= InputBits.UP
	elif _stick.y > dead:
		held |= InputBits.DOWN
	for action in _touches.values():
		if action != "":
			held |= InputReader.ACTIONS[action]
	InputReader.touch_held = held


func _exit_tree() -> void:
	InputReader.touch_held = 0


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var line := Color(1, 1, 1, 0.35)
	var fill := Color(1, 1, 1, 0.08)
	var lit := Color(1, 0.9, 0.6, 0.3)
	# The stick.
	draw_circle(STICK, STICK_R, fill)
	draw_arc(STICK, STICK_R, 0, TAU, 48, line, 2.0)
	draw_circle(STICK + _stick, 26, Color(1, 1, 1, 0.25))
	# The buttons.
	var down := _touches.values()
	for b in _buttons():
		var c: Vector2 = b[1]
		var r: float = b[2]
		draw_circle(c, r, lit if str(b[0]) in down else fill)
		draw_arc(c, r, 0, TAU, 32, line, 2.0)
		var lines := str(b[3]).split("\n")
		var size := 11 if lines.size() > 1 else 13
		for n in lines.size():
			var w := font.get_string_size(lines[n], HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
			var y := c.y + (n - (lines.size() - 1) / 2.0) * (size + 1) + size * 0.35
			draw_string(font, Vector2(c.x - w / 2.0, y), lines[n], HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(1, 1, 1, 0.8))
	# Menu.
	draw_rect(MENU_RECT, fill)
	draw_rect(MENU_RECT, line, false, 1.5)
	var mw := font.get_string_size("Menu", HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	draw_string(font, Vector2(MENU_RECT.get_center().x - mw / 2.0, MENU_RECT.get_center().y + 4), "Menu", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.8))
