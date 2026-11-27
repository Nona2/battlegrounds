extends Control
## Spell Books (title menu): build your own casters before a match. A caster is a name, a head
## (one of the wizards' art), one to three colours in order (the first is the dominant one), a
## season (kept hidden from the opponent), and up to Data.color_cap cards of each of those colours (12 / 6 / 4 / 3), any mix of types. Every non-hidden card
## in the game can be picked, the pre-made characters' cards included. Saved casters show up on the
## select screen after the pre-made characters, with their colours set.
## Saved to Data.CASTERS_PROJECT when run from the Godot editor (so they ship with the game), else
## to the player's own save, Data.CASTERS_LOCAL (in the browser build: the browser's storage), which
## stays out of online matches like the Workshop's cards.
## The UI is built in code, like the menu and the Workshop.

const MENU_SCENE := "res://scenes/menu.tscn"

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
## The text of the card last tapped / pointed at (a phone has no hover for the tooltips).
var _detail: Label
## Bigger card rows for fingers: on a touchscreen, and always in the final game.
var _touch := DisplayServer.is_touchscreen_available() or Data.is_final()
var _cards: VBoxContainer
var _checks := []  # [CheckBox, card name, type]
var _status: Label
## The card list's scroll box (it follows the focused tick box).
var _scroll: ScrollContainer
## The on-screen keyboard for typing the name with a pad (A on the name opens it).
var _keys: PanelContainer
var _first_key: Button


func _ready() -> void:
	preload("res://scripts/menu.gd").ensure_pad_ui()
	_path = Data.CASTERS_PROJECT if OS.has_feature("editor") else Data.CASTERS_LOCAL
	Data.load_cards()
	_casters = _read(_path)
	_mode = maxi(GameConfig.play_mode, 0)
	_build_ui()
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


func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = View.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	# Left: your casters.
	var left := VBoxContainer.new()
	left.position = Vector2(12, 10)
	left.custom_minimum_size = Vector2(200, 520)
	left.add_theme_constant_override("separation", 6)
	add_child(left)
	var title := Label.new()
	title.text = "SPELL BOOKS"
	var mode_l := Label.new()
	mode_l.text = str(Data.MODES[_mode][0]).capitalize()
	mode_l.add_theme_font_size_override("font_size", 11)
	mode_l.add_theme_color_override("font_color", Color(0.8, 0.75, 0.65))
	title.add_theme_font_size_override("font_size", 17)
	title.add_theme_color_override("font_color", Color("f3ead0"))
	left.add_child(title)
	if not Data.is_final():
		left.add_child(mode_l)  # (The final game has no modes.)
	var sub := Label.new()
	sub.text = "Your casters"
	sub.add_theme_font_size_override("font_size", 11)
	sub.add_theme_color_override("font_color", Color(0.8, 0.75, 0.65))
	left.add_child(sub)
	_list = ItemList.new()
	_list.custom_minimum_size = Vector2(200, 250)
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
	save.custom_minimum_size = Vector2(0, 36)
	save.pressed.connect(_on_save)
	left.add_child(save)
	var back := Button.new()
	back.text = "Back to menu"
	back.pressed.connect(func(): get_tree().change_scene_to_file(MENU_SCENE))
	left.add_child(back)
	_status = Label.new()
	_status.custom_minimum_size = Vector2(200, 90)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_font_size_override("font_size", 11)
	_status.add_theme_color_override("font_color", Color(0.8, 0.75, 0.65))
	left.add_child(_status)
	var pad_help := Label.new()
	pad_help.text = "Pad: d-pad / stick move · A pick, tick, open · B back · LB casters · RB cards · Start save · A on the name: letters"
	pad_help.custom_minimum_size = Vector2(200, 0)
	pad_help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pad_help.add_theme_font_size_override("font_size", 10)
	pad_help.add_theme_color_override("font_color", Color(0.7, 0.66, 0.58))
	left.add_child(pad_help)

	# Right: the caster being built.
	var col := VBoxContainer.new()
	col.position = Vector2(224, 10)
	col.custom_minimum_size = Vector2(724, 520)
	col.add_theme_constant_override("separation", 6)
	add_child(col)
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
	_count = Label.new()
	col.add_child(_count)
	var scroll := ScrollContainer.new()
	# Sized to end inside the screen (the rows above take ~230 px of the 540), so the last row of
	# cards can always be scrolled into view.
	scroll.custom_minimum_size = Vector2(660 if _touch else 724, 248)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true  # Moving through the cards with a pad scrolls them into view.
	_scroll = scroll
	if _touch:
		# Phones: the list doesn't follow a finger (a drag kept ticking cards); big up / down
		# buttons beside it scroll it instead.
		var list_row := HBoxContainer.new()
		list_row.add_theme_constant_override("separation", 6)
		col.add_child(list_row)
		list_row.add_child(scroll)
		var arrows := VBoxContainer.new()
		arrows.add_theme_constant_override("separation", 8)
		list_row.add_child(arrows)
		for k in 2:
			var b := Button.new()
			b.text = "Up" if k == 0 else "Down"
			b.custom_minimum_size = Vector2(56, 120)
			b.add_theme_font_size_override("font_size", 15)
			b.focus_mode = Control.FOCUS_NONE
			var dir := -1 if k == 0 else 1
			b.pressed.connect(func(): _scroll.scroll_vertical += dir * 150)
			arrows.add_child(b)
	else:
		col.add_child(scroll)
	_cards = VBoxContainer.new()
	_cards.custom_minimum_size = Vector2(640 if _touch else 700, 0)
	scroll.add_child(_cards)
	_detail = Label.new()
	_detail.custom_minimum_size = Vector2(724, 32)
	_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail.add_theme_font_size_override("font_size", 12)
	_detail.add_theme_color_override("font_color", Color(0.85, 0.82, 0.72))
	_detail.text = "Tap a card to read it." if _touch else "Point at a card to read it."
	col.add_child(_detail)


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
	_rebuild_cards(e.get("cards", []))
	_sync_generals()


## The chosen colours, in order, without repeats.
func _order() -> Array:
	var order := []
	var cols: Array = Data.mode_colors(_mode)
	for o in _colors:
		var ci: int = cols[o.selected - 1] if o.selected > 0 and o.selected - 1 < cols.size() else -1
		if ci >= 0 and not ci in order:
			order.append(ci)
	return order


## Every card of the chosen colours by type, cheapest first, as tick boxes (hover for the text).
func _rebuild_cards(ticked = null) -> void:
	if ticked == null:
		ticked = _ticked()
	for ch in _cards.get_children():
		ch.queue_free()
	_checks.clear()
	var order := _order()
	for kind in 3:
		var head := Label.new()
		head.text = Data.KIND_NAMES[kind]
		head.add_theme_color_override("font_color", View.KIND_COLORS[kind])
		_cards.add_child(head)
		var grid := GridContainer.new()
		grid.columns = 3
		_cards.add_child(grid)
		var ids := []
		# Duelyst: only the faction's own cards, its Bloodbound spells among them (the neutral
		# ones are a group of their own).
		for c in order:
			for id in Data.mode_cards_of_color(c, _mode):
				if Data.page_of(id) == kind and Data.fits_order(id, order) and not id in ids:
					ids.append(id)
		ids.sort_custom(func(a, b): return Data.CARDS[a]["cost"] < Data.CARDS[b]["cost"])
		for id in ids:
			var cd: Dictionary = Data.CARDS[id]
			var cb := CheckBox.new()
			cb.text = Data.book_label(id)
			cb.tooltip_text = cd["txt"]
			cb.button_pressed = cd["n"] in ticked
			cb.custom_minimum_size = Vector2(230, 0)
			cb.add_theme_font_size_override("font_size", 13 if _touch else 11)
			if _touch:
				cb.custom_minimum_size.y = 34  # Room for a finger.
			var show_text := func(): _detail.text = "%s: %s" % [cd["n"], cd["txt"]]
			cb.mouse_entered.connect(show_text)
			cb.focus_entered.connect(show_text)
			cb.pressed.connect(show_text)
			cb.add_theme_color_override("font_color", View.card_color(id))  # Gold for gold cards.
			if _duelyst() and cd.get("bloodbound", false):
				# Your general's own Bloodbound spell, always in the book; the others can't be.
				var mine: bool = not _general().is_empty() and id == int(_general()["bloodbound"])
				cb.button_pressed = mine
				cb.disabled = true
				cb.tooltip_text = ("Your general's Bloodbound spell. " if mine else "Another general's Bloodbound spell. ") + cd["txt"]
			cb.toggled.connect(func(_b): _count_cards())
			# A red X in front of a card these colours could never pay for (too much of one colour).
			var cell := HBoxContainer.new()
			cell.add_theme_constant_override("separation", 0)
			var mark := Label.new()
			mark.text = "✗" if not Data.payable(id, order.size(), _mode) else ""
			mark.custom_minimum_size = Vector2(12, 0)
			mark.add_theme_color_override("font_color", Color("ff4a4a"))
			mark.tooltip_text = "Too costly: a line holds at most %d mana with %d colours." % [Data.line_cap(order.size(), _mode), order.size()]
			mark.mouse_filter = Control.MOUSE_FILTER_PASS
			cell.add_child(mark)
			cb.custom_minimum_size.x = 196 if _touch else 218
			if _touch:
				# Long names wrap instead of widening the list (it has to leave room for Up / Down).
				cb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				cb.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			cell.add_child(cb)
			grid.add_child(cell)
			_checks.append([cb, cd["n"], kind])
	# A little room under the last row.
	var pad := Control.new()
	pad.custom_minimum_size = Vector2(0, 16)
	_cards.add_child(pad)
	_count_cards()


func _duelyst() -> bool:
	return _mode == Data.MODE_DUELYST


## The Duelyst general picked (Data.DUELYST_GENERALS entry), or {}.
func _general() -> Dictionary:
	return Data.DUELYST_GENERALS[_head] if _duelyst() and _head >= 0 and _head < Data.DUELYST_GENERALS.size() else {}


## A Duelyst general picked: its faction becomes the colour, its voice the voice, and its own
## Bloodbound spell goes in the book.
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
	_rebuild_cards(_ticked())
	_sync_generals()
	_status.text = "%s: %s, with %s." % [g["name"], str(Data.COLOR_NAMES[g["faction"]]).capitalize(),
		Data.CARDS[g["bloodbound"]]["n"] if int(g["bloodbound"]) >= 0 else "no Bloodbound spell"]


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
	_rebuild_cards()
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


func _ticked() -> Array:
	var out := []
	for e in _checks:
		if e[0].button_pressed:
			out.append(e[1])
	return out


## [total, per type], shown with the limits.
func _count_cards() -> Array:
	var per := [0, 0, 0]
	for e in _checks:
		if e[0].button_pressed:
			per[e[2]] += 1
	var total: int = per[0] + per[1] + per[2]
	var ok := Data.book_ok(_ticked(), _order(), _mode, _general().get("sprite", "") if _duelyst() else "")
	_count.text = "%d cards  ·  %s  ·  sorceries %d · creatures %d · enchantments %d%s" % [
		total, Data.color_count_text(_ticked(), _order(), _mode), per[0], per[1], per[2], "  ·  TOO MANY" if not ok else ""]
	_count.add_theme_color_override("font_color", Color("ffe9a8") if ok else Color("ff7a6a"))
	return [total, per]


func _entry() -> Dictionary:
	return {
		"name": _name.text.strip_edges(),
		"head": View.CHAR_DIRS[0] if _duelyst() else View.CHAR_DIRS[_head],
		"sprite": _general()["sprite"] if _duelyst() and not _general().is_empty() else "",
		"colors": _order().map(func(c): return Data.COLOR_NAMES[c]),
		"cards": _ticked(),
		"season": Data.SEASONS[_season.selected],
		"mode": Data.MODE_KEYS[_mode],
		"voice": _voice_names[_voice.selected],
	}


func _on_new() -> void:
	_current = -1
	_list.deselect_all()
	_show({"name": "", "head": View.CHAR_DIRS[0], "colors": [], "cards": []})
	_status.text = "Name your caster, pick a head and one to three colours, tick up to %d cards, then Save." % Data.BOOK_SIZE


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


func _on_save() -> void:
	var e := _entry()
	var counts := _count_cards()
	if e["name"].is_empty():
		_status.text = "Give your caster a name first."
		return
	if e["colors"].is_empty():
		_status.text = "Pick at least one colour."
		return
	if counts[0] == 0:
		_status.text = "Tick at least one card."
		return
	if _order().size() > Data.max_colors(_mode):
		_status.text = "%s allows at most %d colours." % [str(Data.MODES[_mode][0]).capitalize(), Data.max_colors(_mode)]
		return
	if _duelyst() and (_general().is_empty() or int(_general()["faction"]) != _faction()):
		_status.text = "Pick a general of your faction (%s)." % str(Data.COLOR_NAMES[_faction()]).capitalize()
		return
	if _duelyst() and Data.bloodbound_count(e["cards"]) != 1:
		_status.text = "Your general's Bloodbound spell has to be in the book (the red one on the enchantment page)."
		return
	if not Data.book_ok(e["cards"], _order(), _mode, str(e.get("sprite", ""))):
		if _mode == Data.MODE_TRADITIONAL:
			_status.text = "Too many cards: Traditional allows %d, with at most %d sorceries, %d creatures and %d enchantments." % [Data.TRAD_BOOK_SIZE, Data.TRAD_TYPE_CAPS[0], Data.TRAD_TYPE_CAPS[1], Data.TRAD_TYPE_CAPS[2]]
		else:
			_status.text = "Too many cards: at most %d of each colour with %d colour(s)." % [Data.color_cap(_order().size()), _order().size()]
		return
	for k in _casters.size():
		if k != _current and str(_casters[k].get("name", "")).to_upper() == e["name"].to_upper():
			_status.text = "You already have a caster called %s." % e["name"]
			return
	if _current < 0:
		_casters.append(e)
		_current = _casters.size() - 1
	else:
		_casters[_current] = e
	if _write():
		_refresh_list()
		_status.text = "Saved. %s is on the select screen with %d cards." % [e["name"], counts[0]]


func _write() -> bool:
	var f := FileAccess.open(_path, FileAccess.WRITE)
	if f == null:
		_status.text = "Couldn't save (%s)." % error_string(FileAccess.get_open_error())
		return false
	f.store_string(JSON.stringify(_casters, "\t"))
	return true


## Esc (or a pad's B / Back) goes back to the title menu (or closes the letters).
func _unhandled_input(event: InputEvent) -> void:
	if preload("res://scripts/menu.gd").is_back(event):
		get_viewport().set_input_as_handled()
		if _keys.visible:
			_close_keys()
		else:
			get_tree().change_scene_to_file(MENU_SCENE)


## Phones: a finger moving on the card list does nothing (the list would scroll and tick cards);
## only taps get through. The ▲ / ▼ buttons scroll it.
func _touch_scroll(event: InputEvent) -> bool:
	if not _touch or not _scroll.get_global_rect().has_point(event.position if "position" in event else Vector2(-1, -1)):
		return false
	var moving: bool = event is InputEventScreenDrag or (event is InputEventMouseMotion and event.button_mask != 0)
	if moving:
		get_viewport().set_input_as_handled()
		return true
	return false


## Pad shortcuts: LB to the casters, RB to the cards, Start saves.
func _input(event: InputEvent) -> void:
	if _touch_scroll(event):
		return
	if not (event is InputEventJoypadButton and event.pressed) or _keys.visible:
		return
	match event.button_index:
		JOY_BUTTON_LEFT_SHOULDER:
			_list.grab_focus()
		JOY_BUTTON_RIGHT_SHOULDER:
			if not _checks.is_empty():
				_checks[0][0].grab_focus()
		JOY_BUTTON_START:
			_on_save()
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
