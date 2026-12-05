extends Control
## A creature card's picture for menus (Spell Books' Edit Spellbook): its Open Duelyst unit idling,
## with an attack every few seconds; cards without one get the same stand-in the court draws (green
## kaiju for flyers, grey skull head otherwise). Display only, never in the sim.

## Seconds between attacks.
const ATTACK_EVERY := 4.0

static var _frames := {}
static var _tex := {}

var card := -1
var _t := 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	clip_contents = true
	if _frames.is_empty() and FileAccess.file_exists("res://data/duelyst_frames.json"):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://data/duelyst_frames.json"))
		if parsed is Dictionary:
			_frames = parsed


func show_card(id: int) -> void:
	card = id
	_t = 0.0
	visible = id >= 0 and Data.CARDS[id]["k"] == Data.CREATURE
	queue_redraw()


func _process(delta: float) -> void:
	if visible:
		_t += delta
		queue_redraw()


## The card's Duelyst unit ("" none), found like View._creature_art.
static func unit_of(cd: Dictionary) -> String:
	var units: Dictionary = _frames.get("units", {})
	var sprite := str(cd.get("sprite", ""))
	if sprite != "" and units.has(sprite) and _sheet(sprite) != null:
		return sprite
	var cards: Dictionary = _frames.get("cards", {})
	for n in [cd["n"], cd.get("base_n", "")]:
		if cards.has(n) and units.has(str(cards[n])) and _sheet(str(cards[n])) != null:
			return str(cards[n])
	return ""


static func _sheet(u: String) -> Texture2D:
	if not _tex.has(u):
		var path := "res://art/duelyst/%s.png" % u
		_tex[u] = load(path) if ResourceLoader.exists(path) else null
	return _tex[u]


func _draw() -> void:
	if card < 0:
		return
	var cd: Dictionary = Data.CARDS[card]
	var mid := size / 2.0
	# A floor ellipse in the card's colour.
	draw_set_transform(mid + Vector2(0, size.y * 0.32), 0.0, Vector2(1, 0.3))
	draw_circle(Vector2.ZERO, size.y * 0.42, Color(0, 0, 0, 0.18))
	draw_arc(Vector2.ZERO, size.y * 0.42, 0, TAU, 32, Color(View.card_color(card), 0.7), 3.0)
	draw_set_transform(Vector2.ZERO)
	var unit := unit_of(cd)
	if unit != "":
		_draw_duelyst(unit, mid)
	else:
		_draw_stand_in(cd, mid)


func _draw_duelyst(unit: String, mid: Vector2) -> void:
	var anims: Dictionary = _frames["units"][unit]
	# Idle, and an attack once every ATTACK_EVERY seconds (played through once).
	var cycle := fmod(_t, ATTACK_EVERY)
	var anim := "idle"
	var at := _t
	if anims.has("attack"):
		var a: Dictionary = anims["attack"]
		var len_s: float = a["rects"].size() / maxf(float(a["fps"]), 1.0)
		if _t >= ATTACK_EVERY * 0.5 and cycle < len_s:
			anim = "attack"
			at = cycle
	if not anims.has(anim):
		anim = str(anims.keys()[0])
	var a: Dictionary = anims[anim]
	var rects: Array = a["rects"]
	var k := int(at * float(a["fps"]))
	k = mini(k, rects.size() - 1) if anim == "attack" else k % rects.size()
	var r: Array = rects[k]
	var src := Rect2(r[0], r[1], r[2], r[3])
	# Every unit at the same scale (as on the court), standing on the floor ellipse.
	var sc: float = size.y * 2.0 / 100.0
	var dst_size := src.size * sc
	var pos := mid + Vector2(-dst_size.x / 2.0, size.y * 0.32 - dst_size.y * 0.78)
	draw_texture_rect_region(_sheet(unit), Rect2(pos, dst_size), src)


func _draw_stand_in(cd: Dictionary, mid: Vector2) -> void:
	var key := "k_green" if cd.get("fly", false) else "w_grey"
	var sheet: Array = View.SHEETS[key]
	if not _tex.has(key):
		_tex[key] = load(sheet[0])
	var kaiju := key.begins_with("k_")
	var seq: Array = View.KAIJU_WALK if kaiju else View.WRESTLER_WALK
	var cycle := fmod(_t, ATTACK_EVERY)
	if _t >= ATTACK_EVERY * 0.5 and cycle < 0.6:
		seq = View.KAIJU_ATTACK if kaiju else View.WRESTLER_ATTACK
	var frame: int = seq[int(_t * 8.0) % seq.size()]
	var cw: int = sheet[1]
	var ch: int = sheet[2]
	var src := Rect2((frame % sheet[3]) * cw, (frame / sheet[3]) * ch, cw, ch)
	var sc: float = size.y * 0.9 / float(maxi(cw, ch))
	draw_set_transform(mid, -float(sheet[4]), Vector2(sc, sc))
	draw_texture_rect_region(_tex[key], Rect2(-cw / 2.0, -ch / 2.0, cw, ch), src, Color.WHITE)
	draw_set_transform(Vector2.ZERO)
