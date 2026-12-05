extends Control
## Title menu: vs CPU, Local 2P, or Online (over WebRTC). The UI is built in code.
## Wizards and colours are picked inside the match (the select screen is part of the Sim, so it
## works the same online). Online has two ways to connect (same as Starward and Kaiju Clash):
##   - Room code (server): host a room on the signaling server, the friend joins with its 4-letter code.
##   - Copy & paste (no server): the host creates an invite code and sends it to a friend, the
##     friend pastes it and sends back a reply code, the host pastes that, and the match starts.
## In the browser build the code boxes and Copy button are real web page boxes (WebShare) laid over
## the Godot ones, because a game embedded on itch.io can't use the clipboard itself.

const MATCH_SCENE := "res://scenes/game.tscn"
const WORKSHOP_SCENE := "res://scenes/workshop.tscn"
const SPELLBOOKS_SCENE := "res://scenes/spellbooks.tscn"
const SETTINGS_PATH := "user://settings.cfg"
const SETTINGS_VERSION := 1

var _modes: VBoxContainer
## The first screen: the three play modes (GameConfig.play_mode), then _modes.
var _mode_pick: VBoxContainer
var _mode_buttons := []
var _mode_change: Button
var _solo: Button
var _local: Button
var _online: Button
var _workshop: Button
## The court colours button: press (or left / right on it) for the next one.
var _court_btn: Button
## The CPU difficulty button, the same way.
var _cpu_btn: Button
var _spellbooks: Button
var _online_panel: VBoxContainer
var _server_mode: Button
var _paste_mode: Button
var _server_box: VBoxContainer
var _paste_box: VBoxContainer
var _server: LineEdit
var _code: LineEdit
var _host: Button
var _join: Button
var _invite: Button
var _code_out: TextEdit
var _copy: Button
var _code_in: LineEdit
var _use_code: Button
var _status: Label
var _back: Button

var _conn: NetConnection
var _use_server := true
var _heads := []
var _frame := 0


func _ready() -> void:
	ensure_pad_ui()
	for dir in View.CHAR_DIRS:
		_heads.append(load("res://art/%s/head_s.png" % dir))
	_build_ui()
	_solo.pressed.connect(_start_local.bind(GameConfig.Mode.SOLO))
	_local.pressed.connect(_start_local.bind(GameConfig.Mode.LOCAL_2P))
	_online.pressed.connect(_show_online.bind(true))
	_workshop.pressed.connect(func(): get_tree().change_scene_to_file(WORKSHOP_SCENE))
	_spellbooks.pressed.connect(func(): get_tree().change_scene_to_file(SPELLBOOKS_SCENE))
	_server_mode.pressed.connect(_set_online_mode.bind(true))
	_paste_mode.pressed.connect(_set_online_mode.bind(false))
	_host.pressed.connect(_on_host)
	_join.pressed.connect(_on_join)
	_invite.pressed.connect(_on_invite)
	_copy.pressed.connect(_on_copy)
	_use_code.pressed.connect(_on_use_code)
	_code_in.text_submitted.connect(func(_t): _on_use_code())
	_back.pressed.connect(_on_back)
	_code.text_changed.connect(func(t: String):
		var caret := _code.caret_column
		_code.text = t.to_upper()
		_code.caret_column = caret)
	if WebShare.available():
		# The web page boxes sit on top; these only hold the layout.
		for c: Control in [_code_out, _copy, _code_in]:
			c.modulate.a = 0.0
			c.focus_mode = Control.FOCUS_NONE
			c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_load_settings()
	if Data.is_final():
		# The final game: two choices, Battlegrounds (its own card set) or Duelyst; no Card Workshop.
		for k in _mode_buttons.size():
			if _mode_buttons[k] != null and not k in [Data.MODE_NEW, Data.MODE_DUELYST]:
				_mode_buttons[k].visible = false
		if _mode_buttons[Data.MODE_NEW] != null:
			_mode_buttons[Data.MODE_NEW].text = "Battlegrounds\nThe Battlegrounds cards."
		_workshop.visible = false
	if Data.is_south_plus_only():
		# The Plus South+ build: that mode only, picked already, no way to change it; no Workshop.
		GameConfig.play_mode = Data.MODE_SOUTH_PLUS
		_mode_change.visible = false
		_workshop.visible = false
	_show_online(false)
	_show_mode_pick()
	if not GameConfig.online_message.is_empty():
		_show_online(true)
		_status.text = GameConfig.online_message
		GameConfig.online_message = ""


func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var root := VBoxContainer.new()
	root.custom_minimum_size = Vector2(520, 0)
	root.position = Vector2((View.W - 520) / 2.0, 60)
	root.add_theme_constant_override("separation", 10)
	add_child(root)
	var title := Label.new()
	title.text = "BATTLEGROUNDS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 44)
	title.add_theme_color_override("font_color", Color("f3ead0"))
	root.add_child(title)
	var sub := Label.new()
	sub.text = "a Magic: The Gathering Battlegrounds-style duel  ·  choose where to play"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_color_override("font_color", Color(0.8, 0.72, 0.6))
	root.add_child(sub)
	root.add_child(_spacer(16))

	# The modes on a compass: Plus North up, Traditional west, Modern east, Plus South down.
	_mode_pick = VBoxContainer.new()
	root.add_child(_mode_pick)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	_mode_pick.add_child(grid)
	# Duelyst, its own thing, in the middle.
	var spots := [-1, Data.MODE_NORTH, -1, Data.MODE_TRADITIONAL, Data.MODE_DUELYST, Data.MODE_NEW, -1, Data.MODE_SOUTH, -1,
		-1, Data.MODE_SOUTH_PLUS, -1]  # Plus South+ under Plus South.
	_mode_buttons.resize(Data.MODES.size())
	for spot in spots:
		if spot < 0:
			var blank := Control.new()
			blank.custom_minimum_size = Vector2(168, 58)
			grid.add_child(blank)
			if spot == -2:
				var rose := Label.new()
				rose.text = "N\nW + E\nS"
				rose.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				rose.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
				rose.set_anchors_preset(Control.PRESET_FULL_RECT)
				rose.add_theme_color_override("font_color", Color(0.8, 0.72, 0.6, 0.6))
				blank.add_child(rose)
			continue
		var b := _button(grid, "%s\n%s" % [str(Data.MODES[spot][0]).capitalize(), Data.MODES[spot][1]])
		b.custom_minimum_size = Vector2(168, 58)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.add_theme_font_size_override("font_size", 11)
		b.pressed.connect(_pick_mode.bind(spot))
		_mode_buttons[spot] = b

	_modes = VBoxContainer.new()
	_modes.add_theme_constant_override("separation", 8)
	root.add_child(_modes)
	_mode_change = _button(_modes, "")
	_mode_change.pressed.connect(_pick_mode.bind(-1))
	_solo = _button(_modes, "1 Player vs CPU")
	_local = _button(_modes, "2 Players (same keyboard / controllers)")
	_online = _button(_modes, "Online")
	_spellbooks = _button(_modes, "Spell Books (build your casters)")
	_cpu_btn = _button(_modes, "")
	_cpu_btn.pressed.connect(_next_cpu)
	_cpu_btn.gui_input.connect(_cpu_input)
	_show_cpu()
	_court_btn = _button(_modes, "")
	_court_btn.pressed.connect(_next_court)
	_court_btn.gui_input.connect(_court_input)
	_show_court()
	_workshop = _button(_modes, "Card Workshop")
	var help := Label.new()
	help.text = "Pad: LB attack · RB guard · L3 dodge · X sorceries · A creatures · B enchantments · Y back · LT/RT page
P1 keys: WASD · U attack · O guard · Space dodge · J K L I = X A B Y · Q E page
P2 keys: arrows · Num7 attack · Num9 guard · Num0 dodge · Num 4 5 6 8 = X A B Y · Num1 Num3 page"
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help.add_theme_font_size_override("font_size", 12)
	help.add_theme_color_override("font_color", Color(0.75, 0.7, 0.62))
	_modes.add_child(_spacer(10))
	_modes.add_child(help)

	_online_panel = VBoxContainer.new()
	_online_panel.add_theme_constant_override("separation", 8)
	root.add_child(_online_panel)
	var tabs := HBoxContainer.new()
	_online_panel.add_child(tabs)
	_server_mode = _button(tabs, "Room code")
	_paste_mode = _button(tabs, "Copy & paste (no server)")
	for b in [_server_mode, _paste_mode]:
		b.toggle_mode = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	_server_box = VBoxContainer.new()
	_online_panel.add_child(_server_box)
	_server = LineEdit.new()
	_server.placeholder_text = "Signaling server (wss://...)"
	_server_box.add_child(_server)
	var row := HBoxContainer.new()
	_server_box.add_child(row)
	_host = _button(row, "Host a room")
	_code = LineEdit.new()
	_code.placeholder_text = "CODE"
	_code.max_length = 4
	_code.custom_minimum_size = Vector2(90, 0)
	row.add_child(_code)
	_join = _button(row, "Join")
	_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	_paste_box = VBoxContainer.new()
	_online_panel.add_child(_paste_box)
	_invite = _button(_paste_box, "Host: create an invite")
	var out_row := HBoxContainer.new()
	_paste_box.add_child(out_row)
	_code_out = TextEdit.new()
	_code_out.editable = false
	_code_out.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_code_out.custom_minimum_size = Vector2(0, 64)
	_code_out.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	out_row.add_child(_code_out)
	_copy = _button(out_row, "Copy")
	_copy.custom_minimum_size = Vector2(90, 0)
	var in_row := HBoxContainer.new()
	_paste_box.add_child(in_row)
	_code_in = LineEdit.new()
	_code_in.placeholder_text = "Paste the code you received (Ctrl+V)"
	_code_in.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	in_row.add_child(_code_in)
	_use_code = _button(in_row, "Use code")

	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size = Vector2(520, 40)
	_status.add_theme_color_override("font_color", Color(0.75, 0.85, 1.0))
	_online_panel.add_child(_status)
	_back = _button(_online_panel, "Back")


func _spacer(h: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	return c


func _button(parent: Control, text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 36)
	parent.add_child(b)
	return b


func _process(_delta: float) -> void:
	_frame += 1
	queue_redraw()
	_place_web_boxes()
	if _conn == null:
		return
	_conn.poll()
	_status.text = _conn.status
	if not _conn.local_code.is_empty() and _code_out.text != _conn.local_code:
		_set_code_out(_conn.local_code)
		if not WebShare.available():
			_copy.grab_focus()
	if _conn.is_connected_to_peer():
		GameConfig.mode = GameConfig.Mode.ONLINE
		GameConfig.net = _conn
		_conn = null
		get_tree().change_scene_to_file(MATCH_SCENE)
	elif _conn.state == NetConnection.State.FAILED:
		_set_busy(false)


## Backdrop: the arena floor, with the fighters' heads drifting past.
func _draw() -> void:
	draw_rect(Rect2(0, 0, View.W, View.H), View.BG)
	var tile := 80.0
	var off := fmod(_frame * 0.3, tile * 2.0)
	for ty in 9:
		for tx in 14:
			var c := View.FLOOR_A if (tx + ty) % 2 == 0 else View.FLOOR_B
			var r := Rect2(tx * tile - off, ty * tile - off * 0.5, tile, tile)
			draw_rect(r, c.darkened(0.35))
			draw_rect(r, Color(0, 0, 0, 0.2), false, 2.0)
	for k in _heads.size():
		var x := fposmod(k * 150.0 - _frame * 0.5, View.W + 200.0) - 100.0
		var y := 470.0 + sin(_frame * 0.02 + k) * 14.0
		var tex: Texture2D = _heads[k]
		draw_set_transform(Vector2(x, y), 0.0, Vector2(0.55, 0.55))
		draw_texture(tex, -tex.get_size() * 0.5, Color(1, 1, 1, 0.35))
	draw_set_transform(Vector2.ZERO)


func _exit_tree() -> void:
	WebShare.hide_all()


func _place_web_boxes() -> void:
	if not WebShare.available():
		return
	WebShare.place(WebShare.OUT, _code_out)
	WebShare.place(WebShare.COPY, _copy)
	WebShare.place(WebShare.IN, _code_in)
	if _code_in.is_visible_in_tree() and WebShare.take_submit():
		_on_use_code()


## A or X on a pad (J or K on the keyboard) presses the highlighted button, like the game's own
## confirm buttons. Typing in a text box is left alone.
func _input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	var confirm := false
	if event is InputEventJoypadButton:
		confirm = event.button_index in [JOY_BUTTON_A, JOY_BUTTON_X]
	elif event is InputEventKey:
		confirm = event.physical_keycode in [KEY_J, KEY_K]
	if not confirm:
		return
	var focus := get_viewport().gui_get_focus_owner()
	if focus is BaseButton and focus.is_visible_in_tree() and not focus.disabled:
		get_viewport().set_input_as_handled()
		focus.pressed.emit()


## Esc (or a pad's B / Back) goes up a menu: Online -> the buttons -> the mode choice.
func _unhandled_input(event: InputEvent) -> void:
	if not is_back(event):
		return
	if _online_panel.visible:
		get_viewport().set_input_as_handled()
		_on_back()
	elif _modes.visible:
		get_viewport().set_input_as_handled()
		_pick_mode(-1)


## Menus with a pad: A accepts (buttons, tick boxes, dropdown lists) and B cancels, added to
## Godot's ui_accept / ui_cancel if they aren't there (the match reads the pad itself).
static func ensure_pad_ui() -> void:
	for pair in [["ui_accept", JOY_BUTTON_A], ["ui_cancel", JOY_BUTTON_B]]:
		var has := false
		for e in InputMap.action_get_events(pair[0]):
			if e is InputEventJoypadButton and e.button_index == pair[1]:
				has = true
		if not has:
			var ev := InputEventJoypadButton.new()
			ev.button_index = pair[1]
			InputMap.action_add_event(pair[0], ev)


## True for a "go back" press: Esc (ui_cancel, which is also a pad's B) or a pad's Back / Select.
static func is_back(event: InputEvent) -> bool:
	if event.is_action_pressed("ui_cancel"):
		return true
	return event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_BACK

func _start_local(mode: GameConfig.Mode) -> void:
	GameConfig.mode = mode
	GameConfig.net = null
	get_tree().change_scene_to_file(MATCH_SCENE)


## Picks the play mode (or, -1, goes back to the mode screen).
func _pick_mode(k: int) -> void:
	if Data.is_south_plus_only():
		k = Data.MODE_SOUTH_PLUS  # (Its only mode.)
	if Data.is_final() and k >= 0 and k != Data.MODE_DUELYST:
		k = Data.MODE_NEW  # The final game: Battlegrounds or Duelyst only.
	GameConfig.play_mode = k
	_show_mode_pick()


## The mode screen until a play mode is picked, then the usual buttons under it.
func _show_mode_pick() -> void:
	var picking := GameConfig.play_mode < 0
	_mode_pick.visible = picking
	_modes.visible = not picking and not _online_panel.visible
	if picking:
		_online_panel.visible = false
		var first: Button = _mode_buttons[Data.MODE_NEW] if Data.is_final() else _mode_buttons[0]
		first.grab_focus()
	else:
		var mode_name := str(Data.MODES[GameConfig.play_mode][0]).capitalize()
		if Data.is_final() and GameConfig.play_mode == Data.MODE_NEW:
			mode_name = "Battlegrounds"
		_mode_change.text = "Mode: %s  (change)" % mode_name
		_solo.grab_focus()


func _show_online(show: bool) -> void:
	_modes.visible = not show
	_online_panel.visible = show
	if show:
		_set_online_mode(_use_server)
	else:
		_online.grab_focus()


func _set_online_mode(use_server: bool) -> void:
	if _conn:
		_conn.close()
		_conn = null
	_use_server = use_server
	_paste_mode.button_pressed = not use_server
	_server_mode.button_pressed = use_server
	_paste_box.visible = not use_server
	_server_box.visible = use_server
	_set_busy(false)
	_set_code_out("")
	if use_server:
		_status.text = "Host a room and send the 4-letter code to a friend, or type their code and join."
		_host.grab_focus()
	else:
		_status.text = "Host: create an invite and send it to your friend. Friend: paste the invite below, then send your reply back."
		_invite.grab_focus()
	_save_settings()


# --- Copy & paste ---

func _on_invite() -> void:
	_conn = NetConnection.new()
	_conn.create_invite()
	_set_code_out("")
	_invite.disabled = true


func _set_code_out(text: String) -> void:
	_code_out.text = text
	_copy.disabled = text.is_empty()
	WebShare.set_code(text)


func _on_copy() -> void:
	if _code_out.text.is_empty():
		return
	DisplayServer.clipboard_set(_code_out.text)
	_status.text = ("Copied! " if not _status.text.begins_with("Copied!") else "") + _status.text


## The pasted code is the friend's reply if we're hosting and waiting for one; otherwise an invite.
func _on_use_code() -> void:
	var text := (WebShare.pasted() if WebShare.available() else _code_in.text).strip_edges()
	if text.is_empty():
		_status.text = "Paste the code you received into the box first (Ctrl+V)."
		if not WebShare.available():
			_code_in.grab_focus()
		return
	if _conn and _conn.is_host and _conn.state == NetConnection.State.CODE_READY:
		if _conn.accept_reply(text):
			_use_code.disabled = true
		return
	if _conn:
		_conn.close()
	_conn = NetConnection.new()
	_conn.accept_invite(text)
	_invite.disabled = true
	_use_code.disabled = true


# --- Room code (server) ---

func _on_host() -> void:
	_save_settings()
	_conn = NetConnection.new()
	_conn.host(_server.text.strip_edges())
	_set_busy(true)


func _on_join() -> void:
	if _code.text.strip_edges().length() != 4:
		_status.text = "Type the 4-letter room code first."
		_code.grab_focus()
		return
	_save_settings()
	_conn = NetConnection.new()
	_conn.join(_server.text.strip_edges(), _code.text)
	_set_busy(true)


func _on_back() -> void:
	if _conn:
		_conn.close()
		_conn = null
	_set_busy(false)
	_show_online(false)


func _set_busy(busy: bool) -> void:
	_host.disabled = busy
	_join.disabled = busy
	_server.editable = not busy
	_code.editable = not busy
	_invite.disabled = busy
	_use_code.disabled = busy


## The court colours: View.COURTS, kept in the settings with how often each one was played on.
func _next_court(dir := 1) -> void:
	GameConfig.court = (GameConfig.court + dir + View.COURTS.size()) % View.COURTS.size()
	_show_court()
	_save_settings()


func _court_input(event: InputEvent) -> void:
	var d := _side_step(event)
	if d != 0:
		_next_court(d)
	if d != 0 or _is_side(event):
		get_viewport().set_input_as_handled()


## Left / right on a ◀ ▶ button: -1, 1 or 0. An analog stick sends a stream of events while it's
## pushed, so it steps once per push (back near the middle before the next one) and at most every
## SIDE_REPEAT seconds; keys and the d-pad step once per press.
const SIDE_REPEAT := 0.3
var _stick_out := false
var _side_at := -10.0


func _side_step(event: InputEvent) -> int:
	if event is InputEventJoypadMotion and event.axis == JOY_AXIS_LEFT_X:
		if absf(event.axis_value) < 0.35:
			_stick_out = false
			return 0
		if _stick_out or absf(event.axis_value) < 0.6:
			return 0
		_stick_out = true
	elif not (event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right")) or event.is_echo():
		return 0
	var now := Time.get_ticks_msec() / 1000.0
	if now - _side_at < SIDE_REPEAT:
		return 0
	_side_at = now
	if event is InputEventJoypadMotion:
		return -1 if event.axis_value < 0 else 1
	return -1 if event.is_action_pressed("ui_left") else 1


func _is_side(event: InputEvent) -> bool:
	return (event is InputEventJoypadMotion and event.axis == JOY_AXIS_LEFT_X) or event.is_action("ui_left") or event.is_action("ui_right")


func _next_cpu(dir := 1) -> void:
	GameConfig.cpu_level = (GameConfig.cpu_level + dir + Bot.LEVEL_NAMES.size()) % Bot.LEVEL_NAMES.size()
	_show_cpu()
	_save_settings()


func _cpu_input(event: InputEvent) -> void:
	var d := _side_step(event)
	if d != 0:
		_next_cpu(d)
	if d != 0 or _is_side(event):
		get_viewport().set_input_as_handled()


func _show_cpu() -> void:
	if _cpu_btn != null:
		_cpu_btn.text = "CPU: ◀ %s ▶" % Bot.LEVEL_NAMES[GameConfig.cpu_level]


func _show_court() -> void:
	if _court_btn != null:
		_court_btn.text = "Court: ◀ %s ▶   (%d of %d)" % [View.COURTS[GameConfig.court]["name"], GameConfig.court + 1, View.COURTS.size()]


## A match is starting: one more play on this court (the player's picks, kept to see which courts
## people like; only on this machine for now).
static func count_court() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	var key: String = View.COURTS[GameConfig.court]["name"]
	cfg.set_value("court_plays", key, int(cfg.get_value("court_plays", key, 0)) + 1)
	cfg.set_value("view", "court", GameConfig.court)
	cfg.save(SETTINGS_PATH)


func _load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		GameConfig.court = clampi(int(cfg.get_value("view", "court", GameConfig.court)), 0, View.COURTS.size() - 1)
		GameConfig.cpu_level = clampi(int(cfg.get_value("cpu", "level", GameConfig.cpu_level)), 0, Bot.LEVEL_NAMES.size() - 1)
		_show_court()
		_show_cpu()
	if cfg.load(SETTINGS_PATH) == OK and cfg.get_value("online", "version", 0) >= SETTINGS_VERSION:
		GameConfig.signaling_url = cfg.get_value("online", "server", GameConfig.signaling_url)
		_use_server = cfg.get_value("online", "use_server", true)
	_server.text = GameConfig.signaling_url


func _save_settings() -> void:
	GameConfig.signaling_url = _server.text.strip_edges()
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)  # (Keeps the court plays.)
	cfg.set_value("view", "court", GameConfig.court)
	cfg.set_value("cpu", "level", GameConfig.cpu_level)
	cfg.set_value("online", "version", SETTINGS_VERSION)
	cfg.set_value("online", "server", GameConfig.signaling_url)
	cfg.set_value("online", "use_server", _use_server)
	cfg.save(SETTINGS_PATH)
