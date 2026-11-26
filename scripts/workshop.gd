extends Control
## Card Workshop (title menu): make cards and spell books in the game itself.
## Two modes:
##   - Cards: make creatures, sorceries and enchantments.
##       Creatures: name, colour, cost, power / toughness, creature type, flying, keywords, ability,
##       speed, sprite (any overhead sheet in art/, with a scale and tint), an optional empowered
##       cast and legendary (unique; while it's out its slot casts a sorcery set up here).
##       Sorceries: an effect (Data.SPELL_EFFECTS), an amount and targeting tags.
##       Enchantments: an ongoing effect (Data.ENCHANT_EFFECTS, items included) with an amount.
##     Every card has its place in its colour's priority list (which books it lands in by default).
##     Saved to Data.CUSTOM_PROJECT when run from the Godot editor (so it ships with the game),
##     else to the player's own save, CUSTOM_LOCAL (in the browser build: the browser's storage).
##   - Spell books: give a wizard its own 12-card book (colours in order, then up to 12 cards of
##     those colours, at most 9 of a type). That wizard then plays that book. Saved to
##     Data.BOOKS_PROJECT / BOOKS_LOCAL.
## The UI is built in code, like the menu.

const MENU_SCENE := "res://scenes/menu.tscn"
const SPRITES := [
	["k_green", "Kaiju (green)"], ["k_red", "Kaiju (red)"], ["k_gold", "Kaiju (gold)"],
	["k_purple", "Kaiju (purple)"], ["k_pink", "Kaiju (pink)"], ["k_blue", "Kaiju (blue)"],
	["w_grey", "Wrestler (grey)"], ["w_jade", "Wrestler (jade)"], ["w_crimson", "Wrestler (crimson)"],
	["w_blue", "Wrestler (blue)"],
]
const SIZES := ["Small", "Medium", "Large"]
const TYPES := ["creature", "sorcery", "enchantment"]

var _entries: Array = []
var _current := -1
var _path := ""
var _books_path := ""
var _sheets := {}
var _frame := 0
var _loading := false
## Form rows shown only for one card type or when a box is ticked: group -> [[label, control]].
var _rows := {}

var _cards_ui: Control
var _books_ui: Control
var _list: ItemList
var _card_buttons: HBoxContainer
var _type: OptionButton
var _name: LineEdit
var _color: OptionButton
var _cost: SpinBox
var _rank: SpinBox
var _power: SpinBox
var _tough: SpinBox
var _role: OptionButton
var _types: LineEdit
var _fly: CheckBox
var _kw := []
var _ability: OptionButton
var _regen: SpinBox
var _cast_time: SpinBox
var _size: OptionButton
var _sprite: OptionButton
var _scale: SpinBox
var _tint: ColorPickerButton
var _up: CheckBox
var _up_cost: SpinBox
var _up_power: SpinBox
var _up_tough: SpinBox
var _legend: CheckBox
var _alt_name: LineEdit
var _alt_effect: OptionButton
var _alt_amount: SpinBox
var _alt_cost: SpinBox
var _alt_tags := []
var _spell_effect: OptionButton
var _spell_amount: SpinBox
var _spell_tags := []
var _ench_effect: OptionButton
var _ench_amount: SpinBox
var _status: Label
var _preview: Control

# Spell books mode.
var _books := {}  # wizard index (String) -> {"order": [names], "cards": [names]}
## The character whose book is open, and its avatar buttons (the floating heads).
var _wiz := 0
var _wiz_buttons := []
var _book_colors := []  # three OptionButtons: none + the five colours
var _book_list: VBoxContainer
var _book_checks := []  # [CheckBox, card name]
var _book_count: Label


func _ready() -> void:
	preload("res://scripts/menu.gd").ensure_pad_ui()
	var editor := OS.has_feature("editor")
	_path = Data.CUSTOM_PROJECT if editor else Data.CUSTOM_LOCAL
	_books_path = Data.BOOKS_PROJECT if editor else Data.BOOKS_LOCAL
	for key in View.SHEETS:
		_sheets[key] = load(View.SHEETS[key][0])
	_build_ui()
	_entries = Data.read_custom(_path)
	_refresh_list()
	if _entries.is_empty():
		_on_new()
	else:
		_select(0)
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(_books_path)) if FileAccess.file_exists(_books_path) else null
	_books = parsed if parsed is Dictionary else {}
	_show_mode(false)


func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = View.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_cards_ui = Control.new()
	_cards_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_cards_ui)
	_books_ui = Control.new()
	_books_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_books_ui)

	# Left: mode buttons and the saved cards.
	var left := VBoxContainer.new()
	left.position = Vector2(12, 10)
	left.custom_minimum_size = Vector2(200, 520)
	left.add_theme_constant_override("separation", 6)
	add_child(left)
	var title := Label.new()
	title.text = "CARD WORKSHOP"
	title.add_theme_font_size_override("font_size", 17)
	title.add_theme_color_override("font_color", Color("f3ead0"))
	left.add_child(title)
	var modes := HBoxContainer.new()
	left.add_child(modes)
	for m in [["Cards", false], ["Spell books", true]]:
		var b := Button.new()
		b.text = m[0]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_show_mode.bind(m[1]))
		modes.add_child(b)
	_list = ItemList.new()
	_list.custom_minimum_size = Vector2(200, 300)
	_list.item_selected.connect(_select)
	left.add_child(_list)
	var row := HBoxContainer.new()
	_card_buttons = row
	left.add_child(row)
	for b in [["New", _on_new], ["Copy", _on_copy], ["Delete", _on_delete]]:
		var btn := Button.new()
		btn.text = b[0]
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(b[1])
		row.add_child(btn)
	var save := Button.new()
	save.text = "Save"
	save.custom_minimum_size = Vector2(0, 36)
	save.pressed.connect(_on_save)
	left.add_child(save)
	var back := Button.new()
	back.text = "Back to menu"
	back.pressed.connect(func(): get_tree().change_scene_to_file(MENU_SCENE))
	left.add_child(back)

	_build_card_form()
	_build_books()
	_status = Label.new()
	_status.position = Vector2(636, 488)
	_status.size = Vector2(312, 44)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_font_size_override("font_size", 11)
	_status.add_theme_color_override("font_color", Color(0.8, 0.75, 0.65))
	add_child(_status)


func _build_card_form() -> void:
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(224, 10)
	scroll.size = Vector2(400, 520)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_cards_ui.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.custom_minimum_size = Vector2(384, 0)
	grid.add_theme_constant_override("v_separation", 4)
	grid.add_theme_constant_override("h_separation", 8)
	scroll.add_child(grid)

	_type = _options(["Creature", "Sorcery", "Enchantment (and equipment)"])
	_field(grid, "Card type", _type)
	_name = LineEdit.new()
	_name.text_changed.connect(func(_t): _changed())
	_field(grid, "Name", _name)
	_color = _options(Data.COLOR_NAMES.map(func(c: String): return c.capitalize()))
	_field(grid, "Mana colour", _color)
	_cost = _spin(0, 12)
	_field(grid, "Cost", _cost)
	_rank = _spin(1, 13)
	_field(grid, "Place in colour list", _rank)
	_cast_time = _spin(0, 24)
	_field(grid, "Cast time (half seconds, 0 = normal 1 s)", _cast_time)

	# Creature.
	_power = _spin(0, 20)
	_field(grid, "Power", _power, "creature")
	_tough = _spin(1, 20)
	_field(grid, "Toughness", _tough, "creature")
	_role = _options(Data.ROLE_NAMES.map(func(r: String): return r.capitalize()))
	_field(grid, "Creature type", _role, "creature")
	_types = LineEdit.new()
	_types.placeholder_text = "e.g. Elf, Warrior"
	_types.text_changed.connect(func(_t): _changed())
	_field(grid, "Tags (types)", _types, "creature")
	_fly = _check("Flying")
	_field(grid, "Flying", _fly, "creature")
	var kw_box := GridContainer.new()
	kw_box.columns = 2
	for k in Data.KEYWORDS:
		var cb := _check(k[1])
		cb.tooltip_text = k[2]
		kw_box.add_child(cb)
		_kw.append(cb)
	_field(grid, "Traits", kw_box, "creature")
	_ability = _options(Data.ABILITIES.keys().map(func(a: String): return a.capitalize()))
	_field(grid, "Ability", _ability, "creature")
	_regen = _spin(0, 12)
	_field(grid, "Regenerate (cost, 0 = none)", _regen, "creature")
	_size = _options(SIZES)
	_field(grid, "Size (hit area)", _size, "creature")
	_sprite = _options(SPRITES.map(func(s): return s[1]))
	_field(grid, "Sprite", _sprite, "creature")
	_scale = _spin(0.5, 2.0, 0.05)
	_field(grid, "Sprite scale", _scale, "creature")
	_tint = ColorPickerButton.new()
	_tint.color = Color.WHITE
	_tint.custom_minimum_size = Vector2(0, 26)
	_tint.color_changed.connect(func(_c): _changed())
	_field(grid, "Tint", _tint, "creature")
	_up = _check("Has an empowered cast")
	_field(grid, "Empowered", _up, "creature")
	_up_cost = _spin(1, 12)
	_field(grid, "  Empowered cost", _up_cost, "up")
	_up_power = _spin(0, 20)
	_field(grid, "  Empowered power", _up_power, "up")
	_up_tough = _spin(1, 20)
	_field(grid, "  Empowered toughness", _up_tough, "up")
	_legend = _check("Legendary (unique)")
	_field(grid, "Legendary", _legend, "creature")
	_alt_name = LineEdit.new()
	_alt_name.text_changed.connect(func(_t): _changed())
	_field(grid, "  Slot spell name", _alt_name, "legend")
	_alt_effect = _options(Data.SPELL_EFFECTS.keys().map(func(k: String): return k.capitalize()))
	_field(grid, "  Slot spell effect", _alt_effect, "legend")
	_alt_amount = _spin(1, 20)
	_field(grid, "  Slot spell amount", _alt_amount, "legend")
	_alt_cost = _spin(0, 12)
	_field(grid, "  Slot spell cost", _alt_cost, "legend")
	_field(grid, "  Slot spell targets", _tag_box(_alt_tags), "legend")

	# Sorcery.
	_spell_effect = _options(Data.SPELL_EFFECTS.keys().map(func(k: String): return k.capitalize()))
	_field(grid, "Effect", _spell_effect, "sorcery")
	_spell_amount = _spin(1, 20)
	_field(grid, "Amount", _spell_amount, "sorcery")
	_field(grid, "Targets", _tag_box(_spell_tags), "sorcery")

	# Enchantment.
	_ench_effect = _options(Data.ENCHANT_EFFECTS.values().map(func(v): return v[2]))
	_field(grid, "Effect", _ench_effect, "enchantment")
	_ench_amount = _spin(1, 30)
	_field(grid, "Amount (X)", _ench_amount, "enchantment")

	_preview = Control.new()
	_preview.position = Vector2(636, 10)
	_preview.size = Vector2(312, 474)
	_preview.draw.connect(_draw_preview)
	_cards_ui.add_child(_preview)


func _tag_box(store: Array) -> GridContainer:
	var box := GridContainer.new()
	box.columns = 3
	for t in Data.TARGET_TAGS:
		var cb := _check(t[1])
		box.add_child(cb)
		store.append(cb)
	return box


func _build_books() -> void:
	var col := VBoxContainer.new()
	col.position = Vector2(224, 10)
	col.custom_minimum_size = Vector2(724, 470)
	col.add_theme_constant_override("separation", 6)
	_books_ui.add_child(col)
	# Pick a character by its art.
	var avatars := HBoxContainer.new()
	avatars.add_theme_constant_override("separation", 4)
	col.add_child(avatars)
	var group := ButtonGroup.new()
	for k in View.CHAR_DIRS.size():
		var b := Button.new()
		b.toggle_mode = true
		b.button_group = group
		b.icon = load("res://art/%s/head_s.png" % View.CHAR_DIRS[k])
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.custom_minimum_size = Vector2(100, 92)
		b.add_theme_font_size_override("font_size", 10)
		b.pressed.connect(_pick_wizard.bind(k))
		avatars.add_child(b)
		_wiz_buttons.append(b)
	var head := HBoxContainer.new()
	col.add_child(head)
	var l2 := Label.new()
	l2.text = "Colours in order"
	head.add_child(l2)
	for k in Data.MAX_COLORS:
		var o := OptionButton.new()
		o.add_item("-")
		for c in Data.COLOR_NAMES:
			o.add_item(c.capitalize())
		o.item_selected.connect(func(_i): _rebuild_book_list())
		head.add_child(o)
		_book_colors.append(o)
	_book_count = Label.new()
	_book_count.add_theme_color_override("font_color", Color("ffe9a8"))
	col.add_child(_book_count)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(724, 300)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	_book_list = VBoxContainer.new()
	_book_list.custom_minimum_size = Vector2(700, 0)
	scroll.add_child(_book_list)
	var clear := Button.new()
	clear.text = "Clear this wizard's book (back to the colour cut)"
	clear.pressed.connect(_on_clear_book)
	col.add_child(clear)


func _pick_wizard(k: int) -> void:
	_wiz = k
	_load_book()


## Each avatar shows its name, and whether it has a saved book.
func _label_avatars() -> void:
	for k in _wiz_buttons.size():
		var b: Button = _wiz_buttons[k]
		b.text = View.WIZ_NAMES[k] + ("
(saved book)" if _books.has(str(k)) else "")
		b.button_pressed = k == _wiz


func _show_mode(books: bool) -> void:
	_cards_ui.visible = not books
	_books_ui.visible = books
	_list.visible = not books
	_card_buttons.visible = not books
	# The status line sits under the preview for cards, under the left buttons for books.
	_status.position = Vector2(12, 250) if books else Vector2(636, 488)
	_status.size = Vector2(200, 120) if books else Vector2(312, 44)
	if books:
		_load_book()
	_status.text = "Pick a character, its colours, then tick up to 12 cards (9 of a type). Save." if books else ""


func _field(grid: GridContainer, label: String, control: Control, group := "") -> void:
	var l := Label.new()
	l.text = label
	l.add_theme_font_size_override("font_size", 12)
	l.add_theme_color_override("font_color", Color(0.85, 0.8, 0.7))
	grid.add_child(l)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	control.custom_minimum_size.x = maxf(control.custom_minimum_size.x, 210)
	grid.add_child(control)
	if not group.is_empty():
		_rows.get_or_add(group, []).append([l, control])


func _options(items: Array) -> OptionButton:
	var o := OptionButton.new()
	for it in items:
		o.add_item(it)
	o.item_selected.connect(func(_i): _changed())
	return o


func _spin(lo: float, hi: float, step := 1.0) -> SpinBox:
	var sb := SpinBox.new()
	sb.min_value = lo
	sb.max_value = hi
	sb.step = step
	sb.value_changed.connect(func(_v): _changed())
	return sb


func _check(text: String) -> CheckBox:
	var cb := CheckBox.new()
	cb.text = text
	cb.toggled.connect(func(_b): _changed())
	return cb


## Shows the rows that apply to the card type and the ticked boxes.
func _update_rows() -> void:
	var kind: String = TYPES[_type.selected]
	var creature := kind == "creature"
	var show := {
		"creature": creature, "sorcery": kind == "sorcery", "enchantment": kind == "enchantment",
		"up": creature and _up.button_pressed, "legend": creature and _legend.button_pressed,
	}
	for group in _rows:
		for pair in _rows[group]:
			pair[0].visible = show[group]
			pair[1].visible = show[group]


func _process(_delta: float) -> void:
	_frame += 1
	if _cards_ui.visible:
		_preview.queue_redraw()


# --- Cards ---

static func _new_entry() -> Dictionary:
	return {
		"type": "creature", "name": "New Creature", "color": "GREEN", "cost": 2, "power": 2,
		"toughness": 2, "role": "attacker", "flying": false, "keywords": [], "ability": "none",
		"speed": 10, "size": 1, "sprite": "k_green", "scale": 1.0, "tint": "ffffff", "rank": 13,
	}


static func _kind_of(e: Dictionary) -> String:
	var t := str(e.get("type", "creature"))
	return "enchantment" if t == "item" else t


func _refresh_list() -> void:
	_list.clear()
	for e in _entries:
		var kind := _kind_of(e)
		var tag := kind if kind != "creature" else ("legend" if e.get("legendary", false) else "")
		_list.add_item("%s  (%s %d%s)" % [e.get("name", "?"), str(e.get("color", "")).capitalize(), int(e.get("cost", 0)), ", " + tag if tag != "" else ""])
	if _current >= 0 and _current < _entries.size():
		_list.select(_current)


func _set_tags(store: Array, names: Array) -> void:
	for n in Data.TARGET_TAGS.size():
		store[n].button_pressed = Data.TARGET_TAGS[n][1] in names


func _get_tags(store: Array) -> Array:
	var out := []
	for n in Data.TARGET_TAGS.size():
		if store[n].button_pressed:
			out.append(Data.TARGET_TAGS[n][1])
	return out


func _select(i: int) -> void:
	_current = i
	var e: Dictionary = _entries[i]
	_loading = true
	var kind := _kind_of(e)
	_type.select(TYPES.find(kind))
	_name.text = e.get("name", "")
	_color.select(maxi(Data.COLOR_NAMES.find(str(e.get("color", "WHITE")).to_upper()), 0))
	_cost.value = e.get("cost", 1)
	_rank.value = e.get("rank", 13)
	_cast_time.value = e.get("cast_time", 0)
	_power.value = e.get("power", 1)
	_tough.value = e.get("toughness", 1)
	_role.select(maxi(Data.ROLE_NAMES.find(str(e.get("role", "attacker"))), 0))
	_types.text = ", ".join(e.get("types", []))
	_fly.button_pressed = e.get("flying", false)
	for n in Data.KEYWORDS.size():
		_kw[n].button_pressed = Data.KEYWORDS[n][1] in e.get("keywords", [])
	_ability.select(maxi(Data.ABILITIES.keys().find(e.get("ability", "none")), 0))
	_regen.value = e.get("regen", 0)
	_size.select(clampi(int(e.get("size", 1)), 0, 2))
	var sprite_i := 0
	for n in SPRITES.size():
		if SPRITES[n][0] == e.get("sprite", "k_green"):
			sprite_i = n
	_sprite.select(sprite_i)
	_scale.value = e.get("scale", 1.0)
	_tint.color = Color(str(e.get("tint", "ffffff")))
	_up.button_pressed = int(e.get("up_cost", 0)) > 0
	_up_cost.value = e.get("up_cost", int(_cost.value) + 3)
	_up_power.value = e.get("up_power", int(_power.value) + 2)
	_up_tough.value = e.get("up_toughness", int(_tough.value) + 2)
	_legend.button_pressed = e.get("legendary", false)
	var alt: Dictionary = e.get("legend_spell", {})
	_alt_name.text = alt.get("name", "")
	var alt_card := Data.custom_sorcery(alt)
	_alt_effect.select(maxi(Data.SPELL_EFFECTS.keys().find(alt_card["eff"]), 0))
	_alt_amount.value = alt.get("amount", 2)
	_alt_cost.value = alt.get("cost", 2)
	_set_tags(_alt_tags, Data.tag_names(alt_card["aim"]))
	var spell := Data.custom_sorcery(e) if kind == "sorcery" else Data.custom_sorcery({})
	_spell_effect.select(maxi(Data.SPELL_EFFECTS.keys().find(spell["eff"]), 0))
	_spell_amount.value = e.get("amount", 2)
	_set_tags(_spell_tags, Data.tag_names(spell["aim"]))
	var ench_key := str(e.get("effect", e.get("slot", "crusade")))
	_ench_effect.select(maxi(Data.ENCHANT_EFFECTS.keys().find(ench_key), 0))
	_ench_amount.value = e.get("amount", 1)
	_loading = false
	_update_rows()
	_list.select(i)
	_status.text = ""


## The form as an entry (the JSON shape Data.custom_card reads).
func _form_entry() -> Dictionary:
	var name := _name.text.strip_edges()
	var kind: String = TYPES[_type.selected]
	var e := {
		"type": kind, "color": Data.COLOR_NAMES[_color.selected],
		"cost": int(_cost.value), "rank": int(_rank.value), "cast_time": int(_cast_time.value),
		"name": name if not name.is_empty() else "New " + kind.capitalize(),
	}
	match kind:
		"sorcery":
			e["effect"] = Data.SPELL_EFFECTS.keys()[_spell_effect.selected]
			e["amount"] = int(_spell_amount.value)
			e["targets"] = _get_tags(_spell_tags)
			return e
		"enchantment":
			e["effect"] = Data.ENCHANT_EFFECTS.keys()[_ench_effect.selected]
			e["amount"] = int(_ench_amount.value)
			return e
	var kws := []
	for n in Data.KEYWORDS.size():
		if _kw[n].button_pressed:
			kws.append(Data.KEYWORDS[n][1])
	e.merge({
		"power": int(_power.value), "toughness": int(_tough.value),
		"role": Data.ROLE_NAMES[_role.selected], "flying": _fly.button_pressed, "keywords": kws,
		"types": Array(_types.text.split(",", false)).map(func(s: String): return s.strip_edges().capitalize()).filter(func(s: String): return not s.is_empty()),
		"ability": Data.ABILITIES.keys()[_ability.selected], "regen": int(_regen.value),
		"size": _size.selected, "sprite": SPRITES[_sprite.selected][0], "scale": snappedf(_scale.value, 0.05),
		"tint": _tint.color.to_html(false),
	})
	if _up.button_pressed:
		e["up_cost"] = int(_up_cost.value)
		e["up_power"] = int(_up_power.value)
		e["up_toughness"] = int(_up_tough.value)
	if _legend.button_pressed:
		e["legendary"] = true
		e["legend_spell"] = {
			"name": _alt_name.text.strip_edges() if not _alt_name.text.strip_edges().is_empty() else e["name"] + "'s Gift",
			"effect": Data.SPELL_EFFECTS.keys()[_alt_effect.selected], "amount": int(_alt_amount.value),
			"cost": int(_alt_cost.value), "targets": _get_tags(_alt_tags),
		}
	return e


func _changed() -> void:
	if _loading:
		return
	if _books_ui.visible:
		_count_book()
		return
	if _current < 0:
		return
	# A card still called "New Creature" follows its type ("New Sorcery"...).
	var kind: String = TYPES[_type.selected]
	if _name.text.begins_with("New ") and _name.text != "New " + kind.capitalize():
		_loading = true
		_name.text = "New " + kind.capitalize()
		_loading = false
	_update_rows()
	_entries[_current] = _form_entry()
	_status.text = "Not saved yet."


func _on_new() -> void:
	_entries.append(_new_entry())
	_current = _entries.size() - 1
	_refresh_list()
	_select(_current)
	_status.text = "Not saved yet."


func _on_copy() -> void:
	if _current < 0:
		return
	var e: Dictionary = _entries[_current].duplicate(true)
	e["name"] = str(e["name"]) + " copy"
	_entries.append(e)
	_current = _entries.size() - 1
	_refresh_list()
	_select(_current)
	_status.text = "Not saved yet."


func _on_delete() -> void:
	if _current < 0 or _books_ui.visible:
		return
	_entries.remove_at(_current)
	_current = mini(_current, _entries.size() - 1)
	_write_json(_path, _entries)
	_refresh_list()
	if _current >= 0:
		_select(_current)
	_status.text = "Deleted (saved)."


func _on_save() -> void:
	if _books_ui.visible:
		_save_book()
		return
	if _current >= 0:
		_entries[_current] = _form_entry()
	if _write_json(_path, _entries):
		_refresh_list()
		_status.text = "Saved to %s. It's a card in the game now; add it to a wizard under Spell books." % _path


func _write_json(path: String, value) -> bool:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		_status.text = "Couldn't save to %s." % path
		return false
	f.store_string(JSON.stringify(value, "\t"))
	f.close()
	Data.load_cards()
	return true


# --- Spell books ---

func _load_book() -> void:
	_label_avatars()
	var b: Dictionary = _books.get(str(_wiz), {})
	var order: Array = b.get("order", [])
	_loading = true
	for k in Data.MAX_COLORS:
		var ci := Data.COLOR_NAMES.find(str(order[k]).to_upper()) if k < order.size() else -1
		_book_colors[k].select(ci + 1)
	_loading = false
	_rebuild_book_list(b.get("cards", []))


## The chosen colours, in order, without repeats.
func _book_order() -> Array:
	var order := []
	for o in _book_colors:
		var ci: int = o.selected - 1
		if ci >= 0 and not ci in order:
			order.append(ci)
	return order


func _rebuild_book_list(ticked = null) -> void:
	if ticked == null:
		ticked = _ticked_names()
	for ch in _book_list.get_children():
		ch.queue_free()
	_book_checks.clear()
	var order := _book_order()
	for kind in 3:
		var head := Label.new()
		head.text = Data.KIND_NAMES[kind]
		head.add_theme_color_override("font_color", View.KIND_COLORS[kind])
		_book_list.add_child(head)
		var grid := GridContainer.new()
		grid.columns = 3
		_book_list.add_child(grid)
		for c in order:
			for id in Data.cards_of_color(c):
				var cd: Dictionary = Data.CARDS[id]
				if Data.page_of(id) != kind:
					continue
				var cb := CheckBox.new()
				cb.text = "%s%s" % [Data.book_label(id), " *" if cd.get("custom", false) else ""]
				cb.button_pressed = cd["n"] in ticked
				cb.custom_minimum_size = Vector2(230, 0)
				cb.toggled.connect(func(_b): _count_book())
				cb.add_theme_color_override("font_color", View.MANA_COLORS[c])
				grid.add_child(cb)
				_book_checks.append([cb, cd["n"], kind])
	_count_book()


func _ticked_names() -> Array:
	var out := []
	for pair in _book_checks:
		if pair[0].button_pressed:
			out.append(pair[1])
	return out


## [total, per type] of the ticked cards, shown with the limits.
func _count_book() -> Array:
	var per := [0, 0, 0]
	var total := 0
	for pair in _book_checks:
		if pair[0].button_pressed:
			per[pair[2]] += 1
			total += 1
	var ok := Data.book_ok(_ticked_names(), _book_order())
	_book_count.text = "%d cards  ·  %s  ·  sorceries %d · creatures %d · enchantments %d%s  · * = Workshop card" % [
		total, Data.color_count_text(_ticked_names(), _book_order()), per[0], per[1], per[2], "  ·  TOO MANY" if not ok else ""]
	_book_count.add_theme_color_override("font_color", Color("ffe9a8") if ok else Color("ff7a6a"))
	return [total, per]


func _save_book() -> void:
	var order := _book_order()
	_count_book()
	if order.is_empty():
		_status.text = "Pick at least one colour first."
		return
	if not Data.book_ok(_ticked_names(), order):
		_status.text = "Too many cards: at most %d of each colour with %d colour(s)." % [Data.color_cap(order.size()), order.size()]
		return
	_books[str(_wiz)] = {"order": order.map(func(c): return Data.COLOR_NAMES[c]), "cards": _ticked_names()}
	if _write_json(_books_path, _books):
		_label_avatars()
		_status.text = "Saved. %s now plays this book (colours %s)." % [View.WIZ_NAMES[_wiz], ", ".join(order.map(func(c): return Data.COLOR_NAMES[c].capitalize()))]


func _on_clear_book() -> void:
	_books.erase(str(_wiz))
	if _write_json(_books_path, _books):
		_load_book()
		_status.text = "%s plays the normal colour cut again." % View.WIZ_NAMES[_wiz]


# --- Preview ---

func _draw_preview() -> void:
	var p := _preview
	p.draw_rect(Rect2(Vector2.ZERO, p.size), Color(0, 0, 0, 0.35))
	if _current < 0:
		return
	var e := _form_entry()
	var card := Data.custom_card(e)
	var c: int = card["c"]
	var font := ThemeDB.fallback_font
	p.draw_rect(Rect2(0, 0, p.size.x, 4), View.MANA_COLORS[c])
	p.draw_string(font, Vector2(14, 30), card["n"], HORIZONTAL_ALIGNMENT_LEFT, 240, 17, Color.WHITE)
	var cc := Vector2(p.size.x - 26, 24)
	p.draw_circle(cc, 13, View.MANA_COLORS[c])
	p.draw_string(font, cc + Vector2(-13, 6), str(card["cost"]), HORIZONTAL_ALIGNMENT_CENTER, 26, 16, View.MANA_DARK[c])
	var y := 300.0
	if card["k"] == Data.CREATURE:
		_draw_creature_preview(p, e, card, c)
		p.draw_string(font, Vector2(14, 290), "%d / %d" % [card["p"], card["t"]], HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color("ffe9a8"))
		var line := "%s%s creature · %s" % ["Legendary " if card.get("legend", false) else "", Data.COLOR_NAMES[c].capitalize(), Data.ROLE_NAMES[card["role"]]]
		p.draw_string(font, Vector2(104, 284), line, HORIZONTAL_ALIGNMENT_LEFT, 200, 11, Color(1, 1, 1, 0.7))
		y = 316.0
	else:
		var kind := "Sorcery" if card["k"] == Data.SORCERY else "Enchantment"
		p.draw_string(font, Vector2(14, 70), "%s %s" % [Data.COLOR_NAMES[c].capitalize(), kind.to_lower()], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, View.KIND_COLORS[card["k"]])
		y = 110.0
	for text_line in _wrap(card["txt"], 44):
		p.draw_string(font, Vector2(14, y), text_line, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)
		y += 17.0
	var r: int = e["rank"]
	y = 420.0
	p.draw_string(font, Vector2(14, y), "Place %d in the %s list. In spell books:" % [r, Data.COLOR_NAMES[c].capitalize()], HORIZONTAL_ALIGNMENT_LEFT, 290, 12, Color(0.85, 0.8, 0.7))
	var books := [["mono", 12], ["2 colours", 6], ["3 colours", 4]]
	for n in books.size():
		var yes: bool = r <= books[n][1]
		p.draw_string(font, Vector2(14 + n * 98, y + 20), ("YES " if yes else "no ") + books[n][0], HORIZONTAL_ALIGNMENT_LEFT, 96, 12, Color("7dff8a") if yes else Color(1, 1, 1, 0.4))
	p.draw_string(font, Vector2(14, y + 40), "Or add it to a wizard's own book under Spell books.", HORIZONTAL_ALIGNMENT_LEFT, 296, 10, Color(1, 1, 1, 0.45))


## The creature, walking on the spot, facing up the screen like on the court.
func _draw_creature_preview(p: Control, e: Dictionary, card: Dictionary, c: int) -> void:
	var sheet: Array = View.SHEETS[e["sprite"]]
	var kaiju: bool = str(e["sprite"]).begins_with("k_")
	var seq: Array = View.KAIJU_WALK if kaiju else View.WRESTLER_WALK
	var frame: int = seq[(_frame / 8) % seq.size()]
	var cw: int = sheet[1]
	var ch: int = sheet[2]
	var src := Rect2((frame % sheet[3]) * cw, (frame / sheet[3]) * ch, cw, ch)
	var scale: float = e["scale"] * (View.KAIJU_SCALE if kaiju else View.WRESTLER_SCALE) * 1.2
	var center := Vector2(p.size.x / 2, 160)
	var lift := 26.0 + sin(_frame * 0.08) * 5.0 if card["fly"] else 0.0
	var r: float = 18.0 + 8.0 * card["size"]
	p.draw_set_transform(center + Vector2(0, 46), 0.0, Vector2(1, 0.45))
	p.draw_circle(Vector2.ZERO, r * 1.3, Color(0, 0, 0, 0.35))
	p.draw_arc(Vector2.ZERO, r * 1.5, 0, TAU, 32, View.MANA_COLORS[c], 2.0)
	p.draw_set_transform(center - Vector2(0, lift), -PI / 2 - sheet[4], Vector2(scale, scale))
	p.draw_texture_rect_region(_sheets[e["sprite"]], Rect2(-cw / 2.0, -ch / 2.0, cw, ch), src, Color(str(e["tint"])))
	p.draw_set_transform(Vector2.ZERO)


static func _wrap(text: String, width: int) -> Array:
	var lines := []
	var line := ""
	for word in text.split(" "):
		if line.length() + word.length() + 1 > width and not line.is_empty():
			lines.append(line)
			line = ""
		line += ("" if line.is_empty() else " ") + word
	if not line.is_empty():
		lines.append(line)
	return lines


## Esc (or a pad's B / Back) goes back to the title menu.
func _unhandled_input(event: InputEvent) -> void:
	if preload("res://scripts/menu.gd").is_back(event):
		get_viewport().set_input_as_handled()
		get_tree().change_scene_to_file(MENU_SCENE)
