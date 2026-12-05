extends Control
## Spell Books (title menu): build your own casters before a match. A caster is a name, a head
## (one of the wizards' art), one to three colours in order (the first is the dominant one), a
## season (kept hidden from the opponent), a voice, and up to Data.color_cap cards of each of those
## colours (12 / 6 / 4 / 3), any mix of types. Every non-hidden card in the game can be picked, the
## pre-made characters' cards included. Saved casters show up on the select screen after the
## pre-made characters, with their colours set.
## Two screens (the user's, 2026-11-28, after the original's Edit Spellbook): the caster (name,
## head, colours, season, voice), then Accept opens Edit Spellbook: the book as three rows of slots
## (sorceries, creatures, enchantments; X / A / B, three pages each) on the right, the card's text
## on the left, the cards you can add in a strip along the bottom. Cards keep the slots you give
## them ("ordered" in the saved entry; Data.book_for).
## Saved to Data.CASTERS_PROJECT when run from the Godot editor (so they ship with the game), else
## to the player's own save, Data.CASTERS_LOCAL (in the browser build: the browser's storage), which
## stays out of online matches like the Workshop's cards.
## The UI is built in code, like the menu and the Workshop.

const MENU_SCENE := "res://scenes/menu.tscn"
## Cards a page row holds (3 pages of X / A / B).
const ROW_CAP := Data.SLOTS * Data.PAGES
## Cards the bottom strip shows at once.
const POOL_SHOWN := 7
const SLOT_KEYS := ["X", "A", "B"]

var _path := ""
var _casters: Array = []
var _current := -1
var _loading := false

var _list: ItemList
var _name: LineEdit
var _head := 0
var _head_buttons := []
var _colors := []
var _season: OptionButton
## The play mode this screen builds for (the title menu's pick): only its casters are listed, and
## new ones are saved in it.
var _mode := Data.MODE_NEW
## Which entries of _casters the list shows (this mode's), in list order.
var _shown := []
var _voice: OptionButton
## Voice choices: none ("None", only when picked), then every character folder in sounds/ (see Voices).
## A caster without a voice gets View.DEFAULT_VOICE (the user's rule: never default to none).
var _voice_names := ["None"]
var _count: Label
var _summary: Label
var _status: Label
## The on-screen keyboard for typing the name with a pad (A on the name opens it).
var _keys: PanelContainer
var _first_key: Button

## The book: card ids per page (sorceries, creatures, enchantments), in slot order.
var _pages := [[], [], []]

# Edit Spellbook.
var _setup: Control
var _editor: Control
var _ed_title: Label
var _ed_count: Label
var _info_name: Label
var _info_cost: Label
var _info_type: Label
var _info_text: Label
## The creature's picture (scripts/card_portrait.gd), under its name and cost.
var _info_pic: Control
var _row_labels := []
var _row_pages := [0, 0, 0]
var _slot_btns := []  # [row][slot] Button
var _pool_btns := []
var _pool_filter_btns := []
var _pool_kind := -1  # -1: every type
var _pool_start := 0
var _pool_ids := []
var _sel_page := -1
var _sel_idx := -1
var _sel_pool := -1
var _ed_status: Label
var _accept_btn: Button


func _ready() -> void:
	preload("res://scripts/menu.gd").ensure_pad_ui()
	_path = Data.CASTERS_PROJECT if OS.has_feature("editor") else Data.CASTERS_LOCAL
	Data.load_cards()
	_casters = _read(_path)
	_mode = maxi(GameConfig.play_mode, 0)
	_build_ui()
	_build_editor()
	_build_keys()
	_name.gui_input.connect(_on_name_input)
	_refresh_list()
	if _shown.is_empty():
		_on_new()
		_name.grab_focus()
	else:
		_select(0)
		_list.select(0)
		_list.grab_focus()


static func _read(path: String) -> Array:
	if not FileAccess.file_exists(path):
		return []
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Array else []


static func _label(text: String, size: int, color := Color(0.8, 0.75, 0.65)) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = View.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_setup = Control.new()
	_setup.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_setup)

	# Left: your casters.
	var left := VBoxContainer.new()
	left.position = Vector2(12, 10)
	left.custom_minimum_size = Vector2(200, 520)
	left.add_theme_constant_override("separation", 6)
	_setup.add_child(left)
	left.add_child(_label("SPELL BOOKS", 17, Color("f3ead0")))
	if not Data.is_final():
		left.add_child(_label(str(Data.MODES[_mode][0]).capitalize(), 11))  # (The final game has no modes.)
	left.add_child(_label("Your casters", 11))
	_list = ItemList.new()
	_list.custom_minimum_size = Vector2(200, 140)  # (Room below for a general's Bloodbound spell.)
	_list.item_selected.connect(_select)
	left.add_child(_list)
	var row := HBoxContainer.new()
	left.add_child(row)
	for b in [["New", _on_new], ["Copy", _on_copy], ["Delete", _on_delete]]:
		var btn := Button.new()
		btn.text = b[0]
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(b[1])
		row.add_child(btn)
	var save := Button.new()
	save.text = "Save caster"
	save.pressed.connect(_on_save)
	left.add_child(save)
	var back := Button.new()
	back.text = "Back to menu"
	back.pressed.connect(func(): get_tree().change_scene_to_file(MENU_SCENE))
	left.add_child(back)
	_status = _label("", 10, Color(0.88, 0.85, 0.76))
	_status.custom_minimum_size = Vector2(200, 90)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left.add_child(_status)
	var pad_help := _label("Pad: d-pad / stick move · A pick, open · B back · Start: edit the spell book · A on the name: letters", 10, Color(0.7, 0.66, 0.58))
	pad_help.custom_minimum_size = Vector2(200, 0)
	pad_help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left.add_child(pad_help)

	# Right: the caster being built.
	var col := VBoxContainer.new()
	col.position = Vector2(224, 10)
	col.custom_minimum_size = Vector2(724, 520)
	col.add_theme_constant_override("separation", 8)
	_setup.add_child(col)
	var name_row := HBoxContainer.new()
	col.add_child(name_row)
	var nl := Label.new()
	nl.text = "Name"
	name_row.add_child(nl)
	_name = LineEdit.new()
	_name.custom_minimum_size = Vector2(240, 0)
	_name.max_length = 16
	_name.placeholder_text = "Your caster's name"
	name_row.add_child(_name)
	# Head art.
	var heads := HBoxContainer.new()
	heads.add_theme_constant_override("separation", 4)
	col.add_child(heads)
	var group := ButtonGroup.new()
	if _duelyst():
		# Duelyst: pick one of the generals (its sprite, faction and Bloodbound spell come with it).
		var hscroll := ScrollContainer.new()
		hscroll.custom_minimum_size = Vector2(724, 84)
		hscroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		col.remove_child(heads)
		col.add_child(hscroll)
		hscroll.add_child(heads)
		for k in Data.DUELYST_GENERALS.size():
			var g: Dictionary = Data.DUELYST_GENERALS[k]
			var b := Button.new()
			b.toggle_mode = true
			b.button_group = group
			b.icon = _general_icon(str(g["sprite"]))
			b.expand_icon = true
			b.custom_minimum_size = Vector2(72, 72)
			b.tooltip_text = "%s (%s)" % [g["name"], str(Data.COLOR_NAMES[g["faction"]]).capitalize()]
			b.pressed.connect(func(): _pick_general(k))
			heads.add_child(b)
			_head_buttons.append(b)
	else:
		for k in View.CHAR_DIRS.size():
			var b := Button.new()
			b.toggle_mode = true
			b.button_group = group
			b.icon = load("res://art/%s/head_s.png" % View.CHAR_DIRS[k])
			b.expand_icon = true
			b.custom_minimum_size = Vector2(96, 72)
			b.tooltip_text = View.WIZ_NAMES[k].capitalize()
			b.pressed.connect(func(): _head = k)
			heads.add_child(b)
			_head_buttons.append(b)
	# Colours in order.
	var crow := HBoxContainer.new()
	col.add_child(crow)
	var cl := Label.new()
	cl.text = "Colours in order (the first is dominant)"
	crow.add_child(cl)
	for k in Data.MAX_COLORS:
		var o := OptionButton.new()
		o.add_item("-")
		for c in Data.mode_colors(_mode):  # Magic's five, or the six Duelyst factions.
			o.add_item(str(Data.COLOR_NAMES[c]).capitalize())
		o.item_selected.connect(func(_i): if not _loading: _faction_changed())
		crow.add_child(o)
		o.visible = k < Data.max_colors(_mode)  # Only as many as this mode allows.
		_colors.append(o)
	var srow := HBoxContainer.new()
	col.add_child(srow)
	var sl := Label.new()
	sl.text = "Season (kept hidden from your opponent)"
	srow.add_child(sl)
	_season = OptionButton.new()
	for k in Data.SEASONS:
		_season.add_item(str(k).capitalize())
	srow.add_child(_season)
	var vl := Label.new()
	vl.text = "   Voice"
	srow.add_child(vl)
	_voice = OptionButton.new()
	_voice.add_item("None")
	for k in Voices.FILES:
		_voice.add_item(str(k))
		_voice_names.append(str(k))
	srow.add_child(_voice)
	_accept_btn = Button.new()
	_accept_btn.text = "Accept: edit the spell book  ▸"
	_accept_btn.custom_minimum_size = Vector2(320, 44)
	_accept_btn.add_theme_font_size_override("font_size", 16)
	_accept_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_accept_btn.pressed.connect(_open_editor)
	col.add_child(_accept_btn)
	_count = _label("", 13, Color("ffe9a8"))
	col.add_child(_count)
	_summary = _label("", 12, Color(0.85, 0.82, 0.72))
	_summary.custom_minimum_size = Vector2(724, 0)
	_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_summary)


# --- Edit Spellbook ---

func _build_editor() -> void:
	_editor = Control.new()
	_editor.set_anchors_preset(Control.PRESET_FULL_RECT)
	_editor.visible = false
	add_child(_editor)
	var bg := ColorRect.new()
	bg.color = View.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_editor.add_child(bg)
	_ed_title = _label("EDIT SPELLBOOK", 20, Color("f3ead0"))
	_ed_title.position = Vector2(16, 8)
	_editor.add_child(_ed_title)
	_ed_count = _label("", 14, Color("ffe9a8"))
	_ed_count.position = Vector2(520, 12)
	_ed_count.custom_minimum_size = Vector2(424, 0)
	_ed_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_editor.add_child(_ed_count)

	# Left: the card picked.
	var panel := PanelContainer.new()
	panel.position = Vector2(16, 44)
	panel.custom_minimum_size = Vector2(292, 330)
	panel.size = Vector2(292, 330)
	_editor.add_child(panel)
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 6)
	panel.add_child(info)
	_info_name = _label("", 17, Color("f3ead0"))
	_info_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info_name.custom_minimum_size = Vector2(276, 0)
	info.add_child(_info_name)
	_info_cost = _label("", 13, Color("ffe9a8"))
	info.add_child(_info_cost)
	_info_pic = preload("res://scripts/card_portrait.gd").new()
	_info_pic.custom_minimum_size = Vector2(276, 100)
	_info_pic.visible = false
	info.add_child(_info_pic)
	_info_type = _label("", 13)
	_info_type.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info_type.custom_minimum_size = Vector2(276, 0)
	info.add_child(_info_type)
	_info_text = _label("", 14, Color(0.88, 0.85, 0.76))
	_info_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info_text.custom_minimum_size = Vector2(276, 0)
	info.add_child(_info_text)

	# Right: the book, a row per page type, three slots (X / A / B) of one of its three pages.
	for k in 3:
		var y := 40 + k * 112
		var head := _label("", 13, View.KIND_COLORS[k])
		head.position = Vector2(324, y)
		_editor.add_child(head)
		_row_labels.append(head)
		var prev := _arrow("◀", Vector2(320, y + 22), Vector2(28, 84))
		prev.pressed.connect(func(): _flip_row(k, -1))
		var nxt := _arrow("▶", Vector2(916, y + 22), Vector2(28, 84))
		nxt.pressed.connect(func(): _flip_row(k, 1))
		var btns := []
		for j in Data.SLOTS:
			var b := Button.new()
			b.toggle_mode = true
			b.position = Vector2(352 + j * 188, y + 22)
			b.custom_minimum_size = Vector2(180, 84)
			b.size = Vector2(180, 84)
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			b.clip_text = true
			b.add_theme_font_size_override("font_size", 12)
			_picked_style(b)
			b.pressed.connect(func(): _pick_slot(k, j))
			b.mouse_entered.connect(func(): _hover_slot(k, j))
			b.focus_entered.connect(func(): _hover_slot(k, j))
			_editor.add_child(b)
			btns.append(b)
		_slot_btns.append(btns)

	# Bottom: the cards you can add, by type.
	var fx := 16
	for f in [[-1, "All"], [0, "Sorceries"], [1, "Creatures"], [2, "Enchantments"]]:
		var b := Button.new()
		b.toggle_mode = true
		b.text = f[1]
		b.position = Vector2(fx, 380)
		b.custom_minimum_size = Vector2(104, 24)
		b.add_theme_font_size_override("font_size", 11)
		var kind: int = f[0]
		b.pressed.connect(func(): _set_filter(kind))
		_editor.add_child(b)
		_pool_filter_btns.append(b)
		fx += 110
	var hint := _label("Pick a card below, then Add (or pick it again) - it goes in the slot picked above, or at the end.", 11)
	hint.position = Vector2(462, 384)
	_editor.add_child(hint)
	var pl := _arrow("◀", Vector2(16, 410), Vector2(28, 64))
	pl.pressed.connect(func(): _scroll_pool(-1))
	for j in POOL_SHOWN:
		var b := Button.new()
		b.toggle_mode = true
		b.position = Vector2(48 + j * 124, 410)
		b.custom_minimum_size = Vector2(120, 64)
		b.size = Vector2(120, 64)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.clip_text = true
		b.add_theme_font_size_override("font_size", 11)
		_picked_style(b)
		b.pressed.connect(func(): _pick_pool(j))
		b.mouse_entered.connect(func(): _hover_pool(j))
		b.focus_entered.connect(func(): _hover_pool(j))
		_editor.add_child(b)
		_pool_btns.append(b)
	var pr := _arrow("▶", Vector2(916, 410), Vector2(28, 64))
	pr.pressed.connect(func(): _scroll_pool(1))

	var bx := 16
	for b in [["Move left", func(): _move(-1)], ["Move right", func(): _move(1)], ["Remove", _remove], ["Add", _add], ["Accept", _accept], ["Back", _close_editor]]:
		var btn := Button.new()
		btn.text = b[0]
		btn.position = Vector2(bx, 482)
		btn.custom_minimum_size = Vector2(150, 30)
		btn.pressed.connect(b[1])
		_editor.add_child(btn)
		bx += 156
	_ed_status = _label("", 11)
	_ed_status.position = Vector2(16, 516)
	_editor.add_child(_ed_status)


## A picked slot / strip card: a gold frame.
static func _picked_style(b: Button) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.16, 0.13, 0.08)
	sb.border_color = Color("e8c24a")
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(4)
	b.add_theme_stylebox_override("pressed", sb)
	b.add_theme_stylebox_override("hover_pressed", sb)


func _arrow(text: String, pos: Vector2, size: Vector2) -> Button:
	var b := Button.new()
	b.text = text
	b.position = pos
	b.custom_minimum_size = size
	b.size = size
	b.focus_mode = Control.FOCUS_NONE
	_editor.add_child(b)
	return b


func _open_editor() -> void:
	if _order().is_empty():
		_status.text = "Pick at least one colour first."
		return
	_setup.visible = false
	_editor.visible = true
	_ed_title.text = "EDIT SPELLBOOK  ·  %s" % (_name.text.strip_edges() if _name.text.strip_edges() != "" else "New caster")
	_sel_page = -1
	_sel_idx = -1
	_sel_pool = -1
	_row_pages = [0, 0, 0]
	_pool_start = 0
	_set_filter(-1)
	_ed_status.text = "Pad: LB / RB move the picked card · Y add · X remove · Start accept · B back"
	_slot_btns[0][0].grab_focus()


func _close_editor() -> void:
	_editor.visible = false
	_setup.visible = true
	_update_summary()
	_accept_btn.grab_focus()


func _accept() -> void:
	if _on_save():
		_close_editor()
	else:
		_ed_status.text = _status.text


func _flip_row(k: int, dir: int) -> void:
	_row_pages[k] = (_row_pages[k] + dir + Data.PAGES) % Data.PAGES
	_refresh_editor()


func _set_filter(kind: int) -> void:
	_pool_kind = kind
	_pool_start = 0
	_refresh_editor()


func _scroll_pool(dir: int) -> void:
	_pool_start = clampi(_pool_start + dir, 0, maxi(_pool_ids.size() - POOL_SHOWN, 0))
	_refresh_editor()


## A book slot is pressed: with a card from the strip picked (of this row's type), it goes here;
## else this slot is picked (to move it, remove it, or add in front of it).
func _pick_slot(k: int, j: int) -> void:
	var idx: int = _row_pages[k] * Data.SLOTS + j
	if _sel_pool >= 0 and Data.page_of(_sel_pool) == k:
		_sel_page = k
		_sel_idx = mini(idx, _pages[k].size())
		_add()
		return
	_sel_pool = -1
	_sel_page = k
	_sel_idx = idx
	_refresh_editor()


func _pick_pool(j: int) -> void:
	var at := _pool_start + j
	if at >= _pool_ids.size():
		return
	if _sel_pool == _pool_ids[at]:
		_add()  # Picked again: in it goes.
		return
	_sel_pool = _pool_ids[at]
	if _sel_page != Data.page_of(_sel_pool):
		_sel_page = -1
		_sel_idx = -1
	_refresh_editor()


func _hover_slot(k: int, j: int) -> void:
	var idx: int = _row_pages[k] * Data.SLOTS + j
	if idx < _pages[k].size():
		_show_info(_pages[k][idx])


func _hover_pool(j: int) -> void:
	if _pool_start + j < _pool_ids.size():
		_show_info(_pool_ids[_pool_start + j])


## The picked book card trades places with its neighbour (across pages: X on page 2 follows B on page 1).
func _move(dir: int) -> void:
	if _sel_page < 0 or _sel_idx < 0 or _sel_idx >= _pages[_sel_page].size():
		_ed_status.text = "Pick a card in the book to move."
		return
	var q: Array = _pages[_sel_page]
	var to := _sel_idx + dir
	if to < 0 or to >= q.size():
		return
	var tmp: int = q[to]
	q[to] = q[_sel_idx]
	q[_sel_idx] = tmp
	_sel_idx = to
	_row_pages[_sel_page] = to / Data.SLOTS
	_refresh_editor()


func _remove() -> void:
	if _sel_page < 0 or _sel_idx < 0 or _sel_idx >= _pages[_sel_page].size():
		_ed_status.text = "Pick a card in the book to remove."
		return
	var id: int = _pages[_sel_page][_sel_idx]
	if _duelyst() and Data.CARDS[id].get("bloodbound", false):
		_ed_status.text = "Your general's Bloodbound spell stays in the book."
		return
	_pages[_sel_page].remove_at(_sel_idx)
	_sel_idx = mini(_sel_idx, _pages[_sel_page].size())
	_refresh_editor()


func _add() -> void:
	if _sel_pool < 0:
		_ed_status.text = "Pick a card in the strip below to add."
		return
	var k := Data.page_of(_sel_pool)
	if _pages[k].size() >= ROW_CAP:
		_ed_status.text = "That page type is full (%d)." % ROW_CAP
		return
	var names := _ticked()
	names.append(Data.CARDS[_sel_pool]["n"])
	if not Data.book_ok(names, _order(), _mode, _general().get("sprite", "") if _duelyst() else ""):
		_ed_status.text = "No room: %s." % (("at most %d of each colour with %d colour(s)" % [Data.color_cap(_order().size()), _order().size()]) if _mode != Data.MODE_TRADITIONAL else "Traditional's limits")
		return
	var at: int = _sel_idx if _sel_page == k and _sel_idx >= 0 else _pages[k].size()
	at = mini(at, _pages[k].size())
	_pages[k].insert(at, _sel_pool)
	_sel_page = k
	_sel_idx = at
	_row_pages[k] = at / Data.SLOTS
	_ed_status.text = "%s added." % Data.CARDS[_sel_pool]["n"]
	_sel_pool = -1
	_refresh_editor()


func _refresh_editor() -> void:
	if not _editor.visible:
		return
	var counts := _count_cards()
	_ed_count.text = "%d / %d cards%s  ·  %s" % [counts[0], Data.BOOK_SIZE if _mode != Data.MODE_TRADITIONAL else Data.TRAD_BOOK_SIZE,
		" + Bloodbound" if _ticked().size() > counts[0] else "", Data.color_count_text(_ticked(), _order(), _mode)]
	_ed_count.add_theme_color_override("font_color", _count.get_theme_color("font_color"))
	for k in 3:
		_row_labels[k].text = "%s  ·  page %d / %d  ·  %d / %d" % [Data.KIND_NAMES[k], _row_pages[k] + 1, Data.PAGES, _pages[k].size(), ROW_CAP]
		for j in Data.SLOTS:
			var b: Button = _slot_btns[k][j]
			var idx: int = _row_pages[k] * Data.SLOTS + j
			if idx < _pages[k].size():
				var id: int = _pages[k][idx]
				b.text = "%s  ·  %s\n%s" % [SLOT_KEYS[j], Data.cost_text(id), Data.CARDS[id]["n"]]
				b.add_theme_color_override("font_color", View.card_color(id).lightened(0.25))
			else:
				b.text = "%s\n—" % SLOT_KEYS[j]
				b.add_theme_color_override("font_color", Color(0.5, 0.48, 0.44))
			b.set_pressed_no_signal(k == _sel_page and idx == _sel_idx)
	# The strip: cards of these colours not in the book.
	var all := _all_ids()
	var in_book: Array = _pages[0] + _pages[1] + _pages[2]
	_pool_ids = all.filter(func(id): return not id in in_book and (_pool_kind < 0 or Data.page_of(id) == _pool_kind) \
		and not (_duelyst() and Data.CARDS[id].get("bloodbound", false)))
	_pool_start = clampi(_pool_start, 0, maxi(_pool_ids.size() - POOL_SHOWN, 0))
	for j in POOL_SHOWN:
		var b: Button = _pool_btns[j]
		var at := _pool_start + j
		b.visible = at < _pool_ids.size()
		if not b.visible:
			continue
		var id: int = _pool_ids[at]
		var bad := not Data.payable(id, _order().size(), _mode)
		b.text = "%s%s\n%s" % ["✗ " if bad else "", Data.cost_text(id), Data.CARDS[id]["n"]]
		b.tooltip_text = "Too costly: a line holds at most %d mana with %d colours." % [Data.line_cap(_order().size(), _mode), _order().size()] if bad else ""
		b.add_theme_color_override("font_color", Color("ff6a5a") if bad else View.card_color(id).lightened(0.25))
		b.set_pressed_no_signal(id == _sel_pool)
	for f in _pool_filter_btns.size():
		_pool_filter_btns[f].set_pressed_no_signal(f - 1 == _pool_kind)
	if _sel_pool >= 0:
		_show_info(_sel_pool)
	elif _sel_page >= 0 and _sel_idx < _pages[_sel_page].size() and _sel_idx >= 0:
		_show_info(_pages[_sel_page][_sel_idx])
	elif counts[0] == 0:
		_clear_info()


func _clear_info() -> void:
	_info_name.text = "Your spell book"
	_info_cost.text = ""
	_info_pic.show_card(-1)
	_info_type.text = ""
	_info_text.text = "Pick a card in the strip below and Add it. Pick a card in the book to move it (Move left / right) or Remove it. X, A and B are the buttons that cast it in a duel; the arrows turn a row's page."


func _show_info(id: int) -> void:
	var cd: Dictionary = Data.CARDS[id]
	_info_name.text = cd["n"]
	_info_name.add_theme_color_override("font_color", View.card_color(id).lightened(0.35))
	_info_cost.text = "Cost %s%s" % [Data.cost_text(id), "" if Data.payable(id, maxi(_order().size(), 1), _mode) else "  ·  too costly for these colours"]
	var t := str(Data.KIND_NAMES[Data.CARDS[id]["k"]]).capitalize()
	if cd["k"] == Data.CREATURE:
		t = "%d/%d %s%s" % [cd["p"], cd["t"], " ".join(cd.get("types", [])) + " " if not cd.get("types", []).is_empty() else "", t.to_lower()]
	_info_type.text = t
	_info_pic.show_card(id)
	_info_text.text = str(cd["txt"])


# --- The caster ---

func _refresh_list() -> void:
	_list.clear()
	_shown.clear()
	for k in _casters.size():
		var e: Dictionary = _casters[k]
		if Data.mode_of_key(str(e.get("mode", "NEW")), Data.MODE_NEW) != _mode:
			continue  # Another mode's caster: not shown here.
		_shown.append(k)
		var season: String = Data.SEASONS[maxi(Data.SEASONS.find(str(e.get("season", "SPRING")).to_upper()), 0)]
		_list.add_item("%s  (%s, %d cards, %s)" % [e.get("name", "?"), "/".join(e.get("colors", []).map(func(c): return str(c).substr(0, 1))), e.get("cards", []).size(), season.capitalize()])
	if _shown.has(_current):
		_list.select(_shown.find(_current))


func _select(i: int) -> void:
	_current = _shown[i]
	_show(_casters[_current])


func _show(e: Dictionary) -> void:
	_loading = true
	_name.text = e.get("name", "")
	if _duelyst():
		_head = 0
		for k in Data.DUELYST_GENERALS.size():
			if Data.DUELYST_GENERALS[k]["sprite"] == str(e.get("sprite", "")):
				_head = k
	else:
		_head = maxi(View.CHAR_DIRS.find(e.get("head", "")), 0)
	for k in _head_buttons.size():
		_head_buttons[k].button_pressed = k == _head
	_season.select(maxi(Data.SEASONS.find(str(e.get("season", "SPRING")).to_upper()), 0))
	var vn := str(e.get("voice", ""))
	if vn.is_empty() or not vn in _voice_names:
		vn = View.DEFAULT_VOICE
	_voice.select(maxi(_voice_names.find(vn), 0))
	var order: Array = e.get("colors", [])
	for k in Data.MAX_COLORS:
		var ci := Data.mode_colors(_mode).find(Data.COLOR_NAMES.find(str(order[k]).to_upper())) if k < order.size() else -1
		_colors[k].select(ci + 1)
	_loading = false
	# The book: the saved names (of cards these colours offer), in their slots if laid out, else
	# cheapest first as the game used to sort them.
	var all := _all_ids()
	var ids := []
	for n in e.get("cards", []):
		var id := Data.book_name_id(str(n), _mode)  # (Old and renamed names too, like the game reads them.)
		if not id in all:
			id = -1
			for k in all:
				if Data.CARDS[k]["n"] == str(n):
					id = k
					break
		if id >= 0 and not id in ids:
			ids.append(id)
	if e.get("ordered", false):
		_pages = [[], [], []]
		for id in ids:
			_pages[Data.page_of(id)].append(id)
	else:
		_pages = Data.book_from_ids(_order(), ids)
	_sync_generals()
	_update_summary()
	if _duelyst() and not _general().is_empty():
		_general_status(_general())


## The chosen colours, in order, without repeats.
func _order() -> Array:
	var order := []
	var cols: Array = Data.mode_colors(_mode)
	for o in _colors:
		var ci: int = cols[o.selected - 1] if o.selected > 0 and o.selected - 1 < cols.size() else -1
		if ci >= 0 and not ci in order:
			order.append(ci)
	return order


## Every card the chosen colours offer, by type, cheapest first. Duelyst: only the faction's own
## cards, its Bloodbound spells among them (the neutral ones are a group of their own).
func _all_ids() -> Array:
	var order := _order()
	var out := []
	for kind in 3:
		var ids := []
		for c in order:
			for id in Data.mode_cards_of_color(c, _mode):
				if Data.page_of(id) == kind and Data.fits_order(id, order) and not id in ids:
					ids.append(id)
		ids.sort_custom(func(a, b): return Data.CARDS[a]["cost"] < Data.CARDS[b]["cost"])
		out += ids
	return out


## The colours changed: cards they no longer offer leave the book.
func _prune() -> void:
	var all := _all_ids()
	for k in 3:
		_pages[k] = _pages[k].filter(func(id): return id in all)
	_update_summary()


## The setup screen's view of the book: counts and the cards per page, in slot order.
func _update_summary() -> void:
	_count_cards()
	var lines := []
	for k in 3:
		var names := []
		for j in _pages[k].size():
			names.append("%s%d %s" % [SLOT_KEYS[j % Data.SLOTS], j / Data.SLOTS + 1, Data.CARDS[_pages[k][j]]["n"]])
		lines.append("%s: %s" % [str(Data.KIND_NAMES[k]).capitalize(), ", ".join(names) if not names.is_empty() else "-"])
	_summary.text = "\n".join(lines)


func _duelyst() -> bool:
	return _mode == Data.MODE_DUELYST


## The Duelyst general picked (Data.DUELYST_GENERALS entry), or {}.
func _general() -> Dictionary:
	return Data.DUELYST_GENERALS[_head] if _duelyst() and _head >= 0 and _head < Data.DUELYST_GENERALS.size() else {}


## A Duelyst general picked: its faction becomes the colour, its voice the voice, and its own
## Bloodbound spell goes in the book (the others leave it).
func _pick_general(k: int) -> void:
	_head = k
	if k < _head_buttons.size():
		_head_buttons[k].button_pressed = true
	var g := _general()
	if g.is_empty():
		return
	_loading = true
	var ci: int = Data.mode_colors(_mode).find(int(g["faction"]))
	_colors[0].select(ci + 1)
	for n in range(1, _colors.size()):
		_colors[n].select(0)
	var vk: int = _voice_names.find(str(Data.COLOR_NAMES[g["faction"]]).capitalize())
	if vk >= 0:
		_voice.select(vk)
	_loading = false
	_prune()
	for q in _pages:
		for j in range(q.size() - 1, -1, -1):
			if Data.CARDS[q[j]].get("bloodbound", false):
				q.remove_at(j)
	var bb := int(g["bloodbound"])
	if bb >= 0:
		_pages[Data.page_of(bb)].append(bb)
	_sync_generals()
	_update_summary()
	_general_status(g)


## The bottom-left line for a general: its faction, and its Bloodbound spell's name and what it does.
func _general_status(g: Dictionary) -> void:
	var bb := int(g.get("bloodbound", -1))
	var t := "%s: %s." % [g["name"], str(Data.COLOR_NAMES[g["faction"]]).capitalize()]
	if bb >= 0:
		t += "
Bloodbound spell: %s (%s)
%s" % [Data.CARDS[bb]["n"], Data.cost_text(bb), str(Data.CARDS[bb]["txt"])]
	else:
		t += " No Bloodbound spell."
	_status.text = t


## The faction (Duelyst) the book is: its first colour, or -1.
func _faction() -> int:
	var order := _order()
	return order[0] if not order.is_empty() else -1


## Only the chosen faction's generals can be picked; if the one picked isn't of that faction, its
## first general takes over (with its Bloodbound spell).
func _faction_changed() -> void:
	if _duelyst():
		var fac := _faction()
		if fac >= 0 and int(_general().get("faction", -1)) != fac:
			for k in Data.DUELYST_GENERALS.size():
				if int(Data.DUELYST_GENERALS[k]["faction"]) == fac:
					_pick_general(k)
					return
	_prune()
	_sync_generals()


## The general buttons: only the chosen faction's can be pressed (all of them before a faction is
## chosen; picking one chooses it).
func _sync_generals() -> void:
	if not _duelyst():
		return
	var fac := _faction()
	for k in _head_buttons.size():
		var g: Dictionary = Data.DUELYST_GENERALS[k]
		_head_buttons[k].disabled = fac >= 0 and int(g["faction"]) != fac
		_head_buttons[k].visible = not _head_buttons[k].disabled  # Only your faction's generals show.
		_head_buttons[k].button_pressed = k == _head and (fac < 0 or int(g["faction"]) == fac)


## A general's portrait for its button: the first frame of its idle animation.
func _general_icon(sprite: String) -> Texture2D:
	var path := "res://art/duelyst/%s.png" % sprite
	if not ResourceLoader.exists(path) or not FileAccess.file_exists("res://data/duelyst_frames.json"):
		return null
	var frames = JSON.parse_string(FileAccess.get_file_as_string("res://data/duelyst_frames.json"))
	var anims: Dictionary = frames.get("units", {}).get(sprite, {}) if frames is Dictionary else {}
	if anims.is_empty():
		return null
	var r: Array = anims.get("idle", anims.values()[0])["rects"][0]
	var at := AtlasTexture.new()
	at.atlas = load(path)
	at.region = Rect2(r[0], r[1], r[2], r[3])
	return at


## The book's card names, in slot order (sorceries, creatures, enchantments).
func _ticked() -> Array:
	var out := []
	for q in _pages:
		for id in q:
			out.append(Data.CARDS[id]["n"])
	return out


## [total, per type], shown with the limits.
func _count_cards() -> Array:
	var per := [_pages[0].size(), _pages[1].size(), _pages[2].size()]
	var total: int = Data.counted(_ticked()).size()  # (The Bloodbound spell doesn't count.)
	var ok := Data.book_ok(_ticked(), _order(), _mode, _general().get("sprite", "") if _duelyst() else "")
	_count.text = "%d cards%s  ·  %s  ·  sorceries %d · creatures %d · enchantments %d%s" % [
		total, " + Bloodbound" if _ticked().size() > total else "", Data.color_count_text(_ticked(), _order(), _mode), per[0], per[1], per[2], "  ·  TOO MANY" if not ok else ""]
	_count.add_theme_color_override("font_color", Color("ffe9a8") if ok else Color("ff7a6a"))
	return [total, per]


func _entry() -> Dictionary:
	return {
		"name": _name.text.strip_edges(),
		"head": View.CHAR_DIRS[0] if _duelyst() else View.CHAR_DIRS[_head],
		"sprite": _general()["sprite"] if _duelyst() and not _general().is_empty() else "",
		"colors": _order().map(func(c): return Data.COLOR_NAMES[c]),
		"cards": _ticked(),
		"ordered": true,  # The cards keep the slots given them in Edit Spellbook.
		"season": Data.SEASONS[_season.selected],
		"mode": Data.MODE_KEYS[_mode],
		"voice": _voice_names[_voice.selected],
	}


func _on_new() -> void:
	_current = -1
	_list.deselect_all()
	_show({"name": "", "head": View.CHAR_DIRS[0], "colors": [], "cards": []})
	_status.text = "Name your caster, pick a head, one to three colours, a season and a voice, then Accept to fill the spell book (up to %d cards)." % Data.BOOK_SIZE


func _on_copy() -> void:
	if _current < 0:
		return
	var e: Dictionary = _casters[_current].duplicate(true)
	e["name"] = str(e.get("name", "")) + " 2"
	_casters.append(e)
	_current = _casters.size() - 1
	_write()
	_refresh_list()
	_show(e)


func _on_delete() -> void:
	if _current < 0:
		return
	_casters.remove_at(_current)
	_current = -1
	_write()
	_refresh_list()
	_on_new()
	_status.text = "Deleted."


func _on_save() -> bool:
	var e := _entry()
	var counts := _count_cards()
	if e["name"].is_empty():
		_status.text = "Give your caster a name first."
		return false
	if e["colors"].is_empty():
		_status.text = "Pick at least one colour."
		return false
	if counts[0] == 0:
		_status.text = "Put at least one card in the spell book."
		return false
	if _order().size() > Data.max_colors(_mode):
		_status.text = "%s allows at most %d colours." % [str(Data.MODES[_mode][0]).capitalize(), Data.max_colors(_mode)]
		return false
	if _duelyst() and (_general().is_empty() or int(_general()["faction"]) != _faction()):
		_status.text = "Pick a general of your faction (%s)." % str(Data.COLOR_NAMES[_faction()]).capitalize()
		return false
	if _duelyst() and Data.bloodbound_count(e["cards"]) != 1:
		_status.text = "Your general's Bloodbound spell has to be in the book (the red one on the enchantment page)."
		return false
	if not Data.book_ok(e["cards"], _order(), _mode, str(e.get("sprite", ""))):
		if _mode == Data.MODE_TRADITIONAL:
			_status.text = "Too many cards: Traditional allows %d, with at most %d sorceries, %d creatures and %d enchantments." % [Data.TRAD_BOOK_SIZE, Data.TRAD_TYPE_CAPS[0], Data.TRAD_TYPE_CAPS[1], Data.TRAD_TYPE_CAPS[2]]
		else:
			_status.text = "Too many cards: at most %d of each colour with %d colour(s)." % [Data.color_cap(_order().size()), _order().size()]
		return false
	for k in _casters.size():
		if k != _current and str(_casters[k].get("name", "")).to_upper() == e["name"].to_upper():
			_status.text = "You already have a caster called %s." % e["name"]
			return false
	if _current < 0:
		_casters.append(e)
		_current = _casters.size() - 1
	else:
		_casters[_current] = e
	if _write():
		_refresh_list()
		_status.text = "Saved. %s is on the select screen with %d cards." % [e["name"], counts[0]]
		return true
	return false


func _write() -> bool:
	var f := FileAccess.open(_path, FileAccess.WRITE)
	if f == null:
		_status.text = "Couldn't save (%s)." % error_string(FileAccess.get_open_error())
		return false
	f.store_string(JSON.stringify(_casters, "\t"))
	return true


## Esc (or a pad's B / Back) goes back: the letters close, Edit Spellbook goes back to the caster,
## else to the title menu.
func _unhandled_input(event: InputEvent) -> void:
	if preload("res://scripts/menu.gd").is_back(event):
		get_viewport().set_input_as_handled()
		if _keys.visible:
			_close_keys()
		elif _editor.visible:
			_close_editor()
		else:
			get_tree().change_scene_to_file(MENU_SCENE)


## Pad shortcuts. The caster: LB to the casters, Start opens Edit Spellbook. Edit Spellbook: LB / RB
## move the picked card, Y adds, X removes, Start accepts.
func _input(event: InputEvent) -> void:
	if not (event is InputEventJoypadButton and event.pressed) or _keys.visible:
		return
	if _editor.visible:
		match event.button_index:
			JOY_BUTTON_LEFT_SHOULDER:
				_move(-1)
			JOY_BUTTON_RIGHT_SHOULDER:
				_move(1)
			JOY_BUTTON_Y:
				_add()
			JOY_BUTTON_X:
				_remove()
			JOY_BUTTON_START:
				_accept()
			_:
				return
	else:
		match event.button_index:
			JOY_BUTTON_LEFT_SHOULDER:
				_list.grab_focus()
			JOY_BUTTON_START:
				_open_editor()
			_:
				return
	get_viewport().set_input_as_handled()


## A pad's A on the name box opens the letters (a keyboard types as usual).
func _on_name_input(event: InputEvent) -> void:
	if event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_A:
		get_viewport().set_input_as_handled()
		_keys.visible = true
		_first_key.grab_focus()


## The on-screen letters: A-Z, 0-9, space, delete and Done, in a box over the screen.
func _build_keys() -> void:
	_keys = PanelContainer.new()
	_keys.position = Vector2(300, 150)
	_keys.visible = false
	add_child(_keys)
	var box := VBoxContainer.new()
	_keys.add_child(box)
	var head := Label.new()
	head.text = "Name: A types · B or Done closes"
	box.add_child(head)
	var grid := GridContainer.new()
	grid.columns = 10
	box.add_child(grid)
	for ch in "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789":
		var b := Button.new()
		b.text = ch
		b.custom_minimum_size = Vector2(36, 32)
		b.pressed.connect(func(): _type(ch))
		grid.add_child(b)
		if _first_key == null:
			_first_key = b
	for k in [["Space", func(): _type(" ")], ["Delete", func(): _name.text = _name.text.left(-1)], ["Done", _close_keys]]:
		var b := Button.new()
		b.text = k[0]
		b.custom_minimum_size = Vector2(76, 32)
		b.pressed.connect(k[1])
		grid.add_child(b)


func _type(ch: String) -> void:
	if _name.text.length() < _name.max_length:
		_name.text += ch


func _close_keys() -> void:
	_keys.visible = false
	_name.grab_focus()
