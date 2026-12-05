class_name View
extends Node2D
## Draws the Sim's state every frame, from overhead. Reads sim.s only, never changes it, so it
## doesn't matter how often the state is rolled back. The camera is fixed on the whole court.
##   - wizards: the floating kaiju heads with Magmanamus's hands (art/<kaiju>/, art/magmanamus/),
##     hands tinted with the wizard's first colour;
##   - big creatures: the overhead kaiju sheets (fiverrtopdown.png and its colour variants);
##   - small creatures: the overhead wrestler sheets (skullhead_td.png and its variants);
##   - the HUD: life, mana, the hand of cards, and the colour select screen.

const W := 960
const H := 540
## Light sand court (the original's beige floor; the user's, 2026-11-28: the dark Duelyst sprites
## stand out on it), cool slate around it.
const BG := Color("232a36")
const FLOOR_A := Color("cdb994")
const FLOOR_B := Color("c4b08b")
const WALL := Color("3b4352")
## Court lines and floor marks: dark brown on the sand.
const COURT_LINE := Color(0.32, 0.22, 0.12, 0.38)
## The courts (the user's, 2026-11-28): the same court in different colours, like a fighting game's
## stages; the player picks one on the title menu (GameConfig.court), only their own screen shows it.
## bg: around everything; wall: around the court; a / b: the floor tiles; edge: tile edges and
## cracks; line: court lines; rim: the court's frame; net: its core and glow.
const COURTS := [
	{"name": "Sand", "bg": Color("232a36"), "wall": Color("3b4352"), "a": Color("cdb994"), "b": Color("c4b08b"),
		"edge": Color(0.45, 0.33, 0.2, 0.2), "line": Color(0.32, 0.22, 0.12, 0.38), "rim": Color("5a5048"),
		"net": Color(0.85, 0.93, 1.0), "glow": Color(0.4, 0.62, 1.0)},
	{"name": "Frost", "bg": Color("1e2a38"), "wall": Color("33465c"), "a": Color("c9d8e4"), "b": Color("bccddb"),
		"edge": Color(0.25, 0.38, 0.52, 0.22), "line": Color(0.16, 0.3, 0.48, 0.4), "rim": Color("4a6380"),
		"net": Color(1.0, 0.9, 0.75), "glow": Color(1.0, 0.55, 0.3)},
	{"name": "Moss", "bg": Color("1f2a24"), "wall": Color("34463a"), "a": Color("b9c79a"), "b": Color("aebd8f"),
		"edge": Color(0.25, 0.35, 0.18, 0.22), "line": Color(0.2, 0.3, 0.14, 0.4), "rim": Color("4c5a3e"),
		"net": Color(0.95, 0.95, 1.0), "glow": Color(0.55, 0.6, 1.0)},
	{"name": "Marble", "bg": Color("2a2a30"), "wall": Color("45454e"), "a": Color("e2ded6"), "b": Color("d6d1c8"),
		"edge": Color(0.35, 0.33, 0.3, 0.2), "line": Color(0.25, 0.22, 0.2, 0.35), "rim": Color("6a6258"),
		"net": Color(1.0, 0.85, 0.5), "glow": Color(0.9, 0.6, 0.15)},
	{"name": "Clay", "bg": Color("2a2220"), "wall": Color("4a3a34"), "a": Color("d2a585"), "b": Color("c6997a"),
		"edge": Color(0.45, 0.25, 0.15, 0.22), "line": Color(0.35, 0.18, 0.1, 0.38), "rim": Color("6a4a3a"),
		"net": Color(0.85, 0.95, 1.0), "glow": Color(0.35, 0.7, 1.0)},
	{"name": "Dusk", "bg": Color("0f0c12"), "wall": Color("0b090d"), "a": Color("2b2730"), "b": Color("312c37"),
		"edge": Color(0, 0, 0, 0.2), "line": Color(1, 1, 1, 0.16), "rim": Color("4a3d5a"),
		"net": Color(1.0, 0.55, 0.35), "glow": Color(1.0, 0.3, 0.2)},
]


## The court picked on the title menu.
static func court() -> Dictionary:
	return COURTS[clampi(GameConfig.court, 0, COURTS.size() - 1)]
## By player slot.
const P_COLORS := [Color("59d9ff"), Color("ff9a4a")]
## White, blue, black, red, green.
## The five colours, then colourless (Winds of Fate).
## Then the six Duelyst factions: Lyonar, Songhai, Vetruvian, Abyssian, Magmar, Vanar.
const MANA_COLORS := [Color("f3ead0"), Color("4a98e8"), Color("9a78c0"), Color("ee5a3c"), Color("56c25a"), Color("c4c0cc"),
	Color("f0c654"), Color("e0503f"), Color("dba25a"), Color("9a5fd4"), Color("4fb276"), Color("86cfee")]
const MANA_DARK := [Color("8c8270"), Color("1d4f8a"), Color("2a1d38"), Color("7a1e10"), Color("1d5c22"), Color("4a4652"),
	Color("7a5a10"), Color("6e1a12"), Color("6e4a1a"), Color("3a1a5c"), Color("164a2c"), Color("1d4f6a")]
const MANA_LETTERS := ["W", "U", "B", "R", "G", "C", "Ly", "So", "Ve", "Ab", "Ma", "Va"]
## Gold (multicolour) cards' colour in lists and the spell menu.
const GOLD := Color("e8c24a")


## The colour card id is shown in: gold for a gold card, else its mana colour.
static func card_color(id: int) -> Color:
	if Data.CARDS[id].get("bloodbound", false):
		return BLOODBOUND  # A general's Bloodbound spell: blood red, wherever it's listed.
	return GOLD if Data.is_gold(id) else MANA_COLORS[Data.CARDS[id]["c"]]
## Enabled cards (the draw mechanic): their menu boxes glow this green.
const ENABLED_COLOR := Color("7dff8a")
## Duelyst Bloodbound spells (they set off Blood Surge), and the dark of their menu boxes.
const BLOODBOUND := Color("e02a3c")
const BLOODBOUND_DARK := Color("4a0a12")
const CHAR_DIRS := ["magmanamus", "beetlehead", "boarmonkey", "devilsaur", "flymask", "geon3", "warhawg"]
const WIZ_NAMES := ["MAGMANAMUS", "BEETLEHEAD", "BOARMONKEY", "DEVILSAUR", "FLYMASK", "GEON", "WARHAWG"]
const HEAD_SCALE := 0.62
const HAND_SCALE := 0.56
const BODY := 0.95
const BANNERS := ["READY", "FIGHT!", "K.O.", "TIME"]
## Fixed camera: world scale and where the court's top edge sits on screen.
## The whole court fits between the life panels and the spell menus (y 78 to 452).
const COURT_ZOOM := (452.0 - 78.0) / Data.ARENA_H
const COURT_TOP := 78.0

# Creature sheets: [path, cell w, cell h, columns, facing (radians the art faces)].
const SHEETS := {
	"k_green": ["res://art/fiverrtopdown.png", 80, 74, 10, -PI / 2],
	"k_red": ["res://art/variant_red_kaiju.png", 80, 74, 10, -PI / 2],
	"k_gold": ["res://art/variant_gold_kaiju.png", 80, 74, 10, -PI / 2],
	"k_purple": ["res://art/variant_purple_kaiju.png", 80, 74, 10, -PI / 2],
	"k_pink": ["res://art/variant_pink_kaiju.png", 80, 74, 10, -PI / 2],
	"k_blue": ["res://art/variant_blue_kaiju.png", 80, 74, 10, -PI / 2],
	"w_grey": ["res://art/skullhead_td.png", 96, 54, 10, 0.0],
	"w_jade": ["res://art/variant_jade_skull_td.png", 96, 54, 10, 0.0],
	"w_crimson": ["res://art/variant_crimson_skull_td.png", 96, 54, 10, 0.0],
	"w_blue": ["res://art/variant_marship_td.png", 96, 54, 10, 0.0],
}
const KAIJU_WALK := [0, 1, 2, 3, 4, 5]
const KAIJU_ATTACK := [6, 7, 8, 9, 10, 11]
const KAIJU_DEAD := 35
const WRESTLER_WALK := [0, 1, 2, 3, 4, 5, 6]
const WRESTLER_ATTACK := [7, 9, 10, 11, 12]
const WRESTLER_DEAD := 16
## The sheets are drawn small; this brings creatures up to the wizards' size.
const KAIJU_SCALE := 1.9
const WRESTLER_SCALE := 1.75
## Card name -> [sheet, scale, tint]. Anything missing falls back by size and colour.
const CREATURE_ART := {
	"Savannah Lions": ["w_grey", 0.95, Color(1.25, 1.15, 0.9)],
	"White Knight": ["w_grey", 1.0, Color(1.4, 1.4, 1.35)],
	"Serra Angel": ["k_gold", 1.05, Color(1.15, 1.15, 1.1)],
	"Siege Rhino": ["k_gold", 1.3, Color(0.8, 0.85, 0.7)],
	"Eternal Dragon": ["k_gold", 1.45, Color(1.3, 1.3, 1.2)],
	"Primeval Titan": ["k_green", 1.5, Color(0.9, 1.15, 0.85)],
	"Inferno Titan": ["k_red", 1.5, Color(1.2, 0.8, 0.6)],
	"Sower of Temptation": ["w_blue", 0.9, Color(0.9, 1.0, 1.3)],
	"Bloodbraid Elf": ["w_crimson", 1.0, Color(1.2, 1.0, 0.8)],
	"Bogardan Hellkite": ["k_red", 1.45, Color(1.2, 0.85, 0.7)],
	"Loxodon Hierarch": ["k_gold", 1.3, Color(1.1, 1.1, 0.95)],
	"Horned Turtle": ["k_blue", 0.9, Color(0.8, 1.0, 0.9)],
	"Winged Drake": ["k_blue", 0.8, Color(0.85, 1.0, 1.2)],
	"Fighting Drake": ["k_blue", 0.9, Color(0.75, 0.9, 1.2)],
	"Mahamoti Djinn": ["k_blue", 1.35, Color(0.8, 0.85, 1.35)],
	"Tidal Kraken": ["k_blue", 1.45, Color(0.6, 0.8, 1.1)],
	"Suntail Hawk": ["k_gold", 0.7, Color(1.2, 1.05, 0.8)],
	"Youthful Knight": ["w_jade", 0.95, Color(1.25, 1.2, 1.1)],
	"Thunder Spirit": ["k_gold", 0.85, Color(1.0, 1.1, 1.35)],
	"Blessed Orator": ["w_jade", 1.05, Color(1.3, 1.25, 1.0)],
	"Venerable Monk": ["w_jade", 0.95, Color(1.2, 1.1, 0.9)],
	"Warrior Angel": ["k_gold", 1.05, Color(1.3, 1.2, 1.0)],
	"Angel of Retribution": ["k_gold", 1.2, Color(1.35, 1.3, 1.2)],
	"Serra Avatar": ["k_gold", 1.4, Color(1.4, 1.4, 1.25)],
	"Prodigal Sorcerer": ["w_blue", 0.95, Color.WHITE],
	"Wall of Swords": ["k_gold", 0.95, Color(1.25, 1.25, 1.2)],
	"Wall of Air": ["k_blue", 0.9, Color(1.2, 1.35, 1.5, 0.75)],
	"Wall of Bone": ["w_grey", 1.0, Color(1.35, 1.3, 1.2)],
	"Wall of Fire": ["k_red", 0.95, Color(1.4, 0.9, 0.6)],
	"Phantom Warrior": ["w_blue", 1.0, Color(0.8, 0.95, 1.4, 0.6)],
	"Air Elemental": ["k_blue", 1.05, Color(1.1, 1.2, 1.3)],
	"Drudge Skeletons": ["w_grey", 0.9, Color(1.0, 0.95, 1.1)],
	"Hypnotic Specter": ["k_pink", 0.75, Color(0.95, 0.8, 1.0)],
	"Sengir Vampire": ["k_purple", 1.1, Color(0.85, 0.75, 0.95)],
	"Goblin Hero": ["w_crimson", 1.0, Color(0.95, 0.85, 0.8)],
	"Goblin Sky Raider": ["w_crimson", 0.95, Color(1.2, 1.05, 0.9)],
	"Volcanic Dragon": ["k_red", 1.3, Color(1.25, 0.85, 0.6)],
	"Tephraderm": ["k_red", 1.35, Color(0.7, 0.55, 0.5)],
	"Goblin King": ["w_crimson", 1.05, Color(1.35, 1.2, 0.6)],
	"Goblin Arsonist": ["w_crimson", 0.85, Color(1.4, 0.75, 0.45)],
	"Death's-Head Buzzard": ["k_purple", 0.75, Color(0.75, 0.65, 0.8)],
	"Carnophage": ["w_grey", 0.95, Color(0.75, 0.55, 0.7)],
	"Krovikan Vampire": ["k_purple", 1.0, Color(0.9, 0.6, 0.75)],
	"Juzam Djinn": ["k_purple", 1.35, Color(0.7, 0.75, 1.1)],
	"Havoc Demon": ["k_purple", 1.4, Color(1.1, 0.55, 0.6)],
	"Reaver Demon": ["k_purple", 1.5, Color(0.6, 0.5, 0.7)],
	"Harbinger of Night": ["k_purple", 0.9, Color(0.5, 0.45, 0.65)],
	"Scab-Clan Berserker": ["w_crimson", 1.0, Color(1.15, 0.6, 0.55)],
	"Subterranean Scout": ["w_crimson", 0.85, Color(0.75, 0.7, 0.65)],
	"Skyraker Giant": ["k_red", 1.2, Color(1.0, 0.95, 1.15)],
	"Ember Maw": ["k_red", 1.25, Color(1.45, 0.9, 0.5)],
	"Akroan Sergeant": ["w_crimson", 1.0, Color(1.2, 1.05, 0.8)],
	"Enthralling Victor": ["w_crimson", 1.05, Color(1.3, 0.85, 1.1)],
	"Foundry Street Goblin": ["w_crimson", 0.85, Color(0.85, 0.85, 0.9)],
	"Retromancer": ["w_crimson", 1.0, Color(0.95, 0.7, 1.3)],
	"Magma Giant": ["k_red", 1.4, Color(1.3, 0.8, 0.45)],
	"Raging Goblin": ["w_crimson", 0.85, Color.WHITE],
	"Hill Giant": ["k_red", 1.1, Color(1.0, 0.9, 0.8)],
	"Shivan Dragon": ["k_red", 1.45, Color.WHITE],
	"World Ravager": ["k_red", 1.7, Color(1.15, 0.7, 0.55)],
	"Deus of Calamity": ["k_red", 1.45, Color(1.1, 1.0, 0.5)],
	"Deity of Scars": ["k_purple", 1.45, Color(0.8, 1.0, 0.7)],
	"Demigod of Revenge": ["k_purple", 1.2, Color(1.2, 0.6, 0.6)],
	"Beast": ["k_green", 1.1, Color(0.95, 0.8, 0.6)],
	"Llanowar Elves": ["w_jade", 0.85, Color.WHITE],
	"Defiant Elf": ["w_jade", 0.9, Color(1.15, 1.25, 0.95)],
	"Priestess of Titania": ["w_jade", 0.95, Color(1.35, 1.1, 1.35)],
	"Ezuri, Renegade Leader": ["w_jade", 1.2, Color(1.3, 1.25, 0.8)],
	"Avatar of Spring": ["k_green", 1.3, Color(1.35, 1.35, 1.0)],
	"Warden of Spring": ["k_gold", 1.4, Color(0.8, 1.15, 0.75)],
	"Spring Caller": ["k_gold", 1.4, Color(0.8, 1.15, 0.75)],
	"Elvish Warrior": ["w_jade", 1.05, Color(0.85, 1.05, 0.8)],
	"Exploring Dwarf": ["w_grey", 0.9, Color(1.1, 0.95, 0.8)],
	"Invading King": ["w_grey", 1.2, Color(1.3, 1.15, 0.7)],
	"Apprentice Craftsman": ["w_grey", 0.85, Color(1.0, 0.9, 0.8)],
	"Foreman Craftsman": ["w_grey", 0.95, Color(1.2, 1.05, 0.85)],
	"Dwarvish Warrior": ["w_grey", 1.05, Color(1.05, 0.9, 0.75)],
	"Dwarven Knights": ["w_grey", 1.1, Color(0.9, 0.9, 1.0)],
	"Gorilla Chieftain": ["k_green", 1.05, Color(0.75, 0.8, 0.6)],
	"Ancient Silverback": ["k_green", 1.4, Color(0.55, 0.55, 0.5)],
	"Avatar of Might": ["k_green", 1.55, Color(1.15, 1.25, 0.85)],
	"Living Hive": ["k_green", 1.45, Color(0.95, 0.85, 0.45)],
	"Insect": ["w_jade", 0.65, Color(1.0, 0.95, 0.5)],
	"Inkling": ["k_gold", 0.6, Color(0.55, 0.55, 0.65)],
	"Rushwood Elemental": ["k_green", 1.2, Color(0.65, 1.2, 0.75)],
	"Cave Ogre Emissary": ["k_green", 1.05, Color(0.75, 0.8, 0.6)],
	"Ancient Cave Troll": ["k_green", 1.4, Color(0.55, 0.55, 0.5)],
	"Trestle Troll": ["k_green", 1.0, Color(0.6, 0.65, 0.5)],
	"Elven Archers": ["w_jade", 0.9, Color(0.9, 1.2, 0.75)],
	"King of Prosperity": ["w_jade", 1.05, Color(1.35, 1.2, 0.55)],
	"King of Tranquility": ["w_jade", 1.05, Color(0.75, 1.1, 1.35)],
	"King of Obsession": ["w_jade", 1.05, Color(1.35, 0.7, 1.1)],
	"Avatar of Elves": ["k_green", 1.3, Color(1.2, 1.35, 0.9)],
	"Elvish Memory": ["k_gold", 1.15, Color(0.8, 1.25, 0.85)],
	"Shard of the Body": ["k_green", 1.35, Color(0.75, 0.95, 0.75)],
	"Avatar Reconstituted": ["k_green", 1.5, Color(1.4, 1.45, 1.1)],
	"Element of Honor": ["k_green", 1.55, Color(1.15, 1.25, 0.85)],
	"Dwarvish Dragoon": ["k_green", 1.45, Color(0.95, 0.85, 0.45)],
	"Dwarven Cavalry": ["w_jade", 0.65, Color(1.0, 0.95, 0.5)],
	"Rolling Boulder Elemental": ["k_green", 1.2, Color(0.65, 1.2, 0.75)],
	"Grizzly Bears": ["k_green", 0.8, Color(0.9, 0.8, 0.6)],
	"Woodland Druid": ["w_jade", 0.9, Color(1.0, 0.95, 0.8)],
	"Tarmogoyf": ["k_green", 1.0, Color(0.75, 0.7, 0.55)],
	"Craw Wurm": ["k_green", 1.45, Color(0.85, 1.0, 0.75)],
}

var sim: Sim
## Which player is "you" (marked on screen, hand shown). -1: both (local 2P).
var local_player := -1
## Voices: the wizards say the name of the spell they cast (sounds/<Character>/, see Voices). A
## cast is told apart by the frame it started on, so a rollback re-run doesn't say it twice.
const VOICE_ALIAS := {"dwarvenknights": "giantspider", "dwarvishdragoon": "livinghive", "caveogreemissary": "gorillachieftain", "ancientcavetroll": "ancientsilverback", "rollingboulderelemental": "rushwoodelemental", "elementofhonor": "avatarofmight", "exploringdwarf": "defiantelf", "apprenticecraftsman": "llanowarelves", "foremancraftsman": "priestoftitania", "dwarvishwarrior": "elvishwarrior", "engulfingflame": "engulfingflames", "plaguewinds": "plaguewind", "priestessoftitania": "priestoftitania"}
## Remembrance pile sizes last drawn, and skulls flying into it: [player, start frame, from, to].
var _rem_seen := [0, 0]
var _rem_fx := []
var _voice_players := []
var _hurt_players := []
var _voice_said := [-1, -1]
## Voice bookkeeping (presentation only): last phase seen, life last frame, a Taunt cooldown and
## which Taunt is next, and an Intro line waiting to be said (P2's comes a beat after P1's).
var _voice_phase := -1
var _voice_life := [-1, -1]
var _taunt_t := [0, 0]
var _taunt_n := [0, 0]
var _intro_wait := -1
const TAUNT_GAP := 8.0
const TAUNTS := ["Taunt1", "taunt2", "Taunt3"]
## The player the CPU controls, or -1.
var cpu_player := -1
## Phones: the local player's spell menu sits at the bottom right, where the thumb taps its boxes
## (scripts/touch_pad.gd).
var touch_menu := false
const TOUCH_MENU_CENTRE := Vector2(W - 212.0, H - 50.0)
## vs CPU select screen: the CPU is picking its own colours (P1 readied it with none).
var cpu_auto := false
var status_text := ""

var _font: Font
var _heads := []  # [wizard] -> {"e": tex, "ne": ..., "hit": tex, "roar": tex}
var _hands := {}
var _sheets := {}
## One feathered wing (art/fx/wing.png, made by tools/make_wings.py), drawn twice on every flyer.
var _wing: Texture2D
## Open Duelyst creatures (CC0) given to cards: data/duelyst_frames.json (tools/import_duelyst.py):
## {"cards": {card name: unit}, "units": {unit: {anim: {"fps", "rects"}}}}; sheets load on first use.
var _duelyst := {}
var _duelyst_tex := {}
## Duelyst frames are 100-150 px; this brings them to about the size of the other creatures.
const DUELYST_SCALE := 1.35


func _ready() -> void:
	_font = ThemeDB.fallback_font
	for dir in CHAR_DIRS:
		var set := {}
		for k in ["n", "ne", "e", "se", "s"]:
			set[k] = load("res://art/%s/head_%s.png" % [dir, k])
		for k in ["hit", "roar"]:
			var path := "res://art/%s/face_%s.png" % [dir, k]
			set[k] = load(path) if ResourceLoader.exists(path) else set["s"]
		_heads.append(set)
	for k in ["open", "fist", "punch", "punch_hit", "point", "slam_both", "hold_l", "hold_r", "reach_l", "reach_r"]:
		_hands[k] = load("res://art/magmanamus/hand_%s.png" % k)
	for key in SHEETS:
		_sheets[key] = load(SHEETS[key][0])
	_wing = load("res://art/fx/wing.png")
	if FileAccess.file_exists("res://data/duelyst_frames.json"):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://data/duelyst_frames.json"))
		if parsed is Dictionary:
			_duelyst = parsed


func _process(_delta: float) -> void:
	queue_redraw()
	_say_spells()
	_say_events(_delta)


## A wizard who just started casting says the spell's name (if their character has that line).
func _say_spells() -> void:
	if sim == null or sim.s["players"].is_empty():
		return
	for i in 2:
		var p: Dictionary = sim.s["players"][i]
		if p["cast"] < 0:
			continue
		var started: int = sim.s["frame"] - p["cast_t"]
		if started == _voice_said[i]:
			continue
		_voice_said[i] = started
		var stream := voice_line(p["wiz"], Data.CARDS[p["cast"]]["n"])
		if stream == null and Data.CARDS[p["cast"]].has("base_n"):
			stream = voice_line(p["wiz"], Data.CARDS[p["cast"]]["base_n"])  # A renamed card's old line.
		if stream == null:
			continue
		_play_voice(i, stream)


## Plays a line on player i's voice channel (spells, intro, victory, taunts); hurt sounds have a
## channel of their own so they don't cut a spell's name off.
func _play_voice(i: int, stream: AudioStream, hurt := false) -> void:
	if stream == null:
		return
	var pool: Array = _hurt_players if hurt else _voice_players
	while pool.size() < 2:
		var ap := AudioStreamPlayer.new()
		add_child(ap)
		pool.append(ap)
	pool[i].stream = stream
	pool[i].play()


## The other lines: Intro as a duel starts, Victory / Defeat as it ends, a hurt sound by how much
## life was lost (Minor 1-2, Medium 3-4, Major 5+), and a Taunt (in turn, at most every TAUNT_GAP s)
## when you hurt the enemy wizard.
func _say_events(delta: float) -> void:
	if sim == null:
		return
	var s: Dictionary = sim.s
	var phase: int = s["phase"]
	var players: Array = s["players"]
	if phase != _voice_phase:
		if phase == Sim.PH_INTRO and players.size() == 2:
			_play_voice(0, voice_line(players[0]["wiz"], "Intro"))
			_intro_wait = 1
			_voice_life = [players[0]["life"], players[1]["life"]]
		elif phase == Sim.PH_RESULT and players.size() == 2:
			var won: int = s["winner"]
			for i in 2:
				if won >= 0:
					_play_voice(i, voice_line(players[i]["wiz"], "Victory" if i == won else "Defeat"))
		_voice_phase = phase
	if players.size() != 2:
		return
	if _intro_wait >= 0:
		_intro_wait += 1
		if _intro_wait > 90:
			_play_voice(1, voice_line(players[1]["wiz"], "Intro"))
			_intro_wait = -1
	for i in 2:
		_taunt_t[i] = maxf(_taunt_t[i] - delta, 0.0)
	if phase != Sim.PH_FIGHT:
		_voice_life = [players[0]["life"], players[1]["life"]]
		return
	for i in 2:
		var life: int = players[i]["life"]
		var lost: int = _voice_life[i] - life if _voice_life[i] >= 0 else 0
		_voice_life[i] = life
		if lost <= 0 or players[i]["st"] == Sim.ST_DEAD:
			continue
		_play_voice(i, voice_line(players[i]["wiz"], "Minorhurt" if lost <= 2 else ("Mediumhurt" if lost <= 4 else "Majorhurt")), true)
		var o := 1 - i
		if _taunt_t[o] <= 0.0:
			var line := voice_line(players[o]["wiz"], TAUNTS[_taunt_n[o] % TAUNTS.size()])
			if line != null:
				_play_voice(o, line)
				_taunt_t[o] = TAUNT_GAP
				_taunt_n[o] += 1


## Character wiz's voice line for `line` (a card name, or "Victory", "Taunt1"...), or null.
static func voice_line(wiz: int, line: String) -> AudioStream:
	var folder := voice_folder(wiz)
	if folder.is_empty():
		return null
	var key := _voice_key(line)
	# The card's own clip first; the alias (an odd file name in one pack) only if it has none.
	var f: String = Voices.FILES[folder].get(key, "")
	if f.is_empty():
		f = Voices.FILES[folder].get(VOICE_ALIAS.get(key, key), "")
	if f.is_empty():
		return null
	return load("res://sounds/%s/%s" % [folder, f])


## The voice a caster gets when none was chosen (the user's rule: never default to no voice).
const DEFAULT_VOICE := "Narrator"


## The sounds/ folder of character wiz's voice: the one chosen when it was built (Spell Books), else
## the pre-made character's own by name, else DEFAULT_VOICE ("" only if "None" was picked).
static func voice_folder(wiz: int) -> String:
	var pc := Data.precon(wiz)
	if pc.is_empty():
		return ""
	if str(pc.get("voice", "")) == "None":
		return ""
	if Voices.FILES.has(pc.get("voice", "")):
		return pc["voice"]
	for k in Voices.FILES:
		if str(k).to_upper() == str(pc["name"]).to_upper():
			return k
	return DEFAULT_VOICE if Voices.FILES.has(DEFAULT_VOICE) else ""


## A card name as a voice line key: lower case, letters and digits only, without a multi-spell
## form's "+6" ("Monstrous Growth +6" says "Monstrous Growth").
static func _voice_key(line: String) -> String:
	var n := line
	var plus := n.find(" +")
	if plus > 0:
		n = n.substr(0, plus)
	var out := ""
	for ch in n.to_lower():
		if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9"):
			out += ch
	return out


static func _pos(d: Dictionary) -> Vector2:
	return Vector2(d["x"], d["y"]) / float(Sim.ONE)


static func _angle(a: int) -> float:
	return a * TAU / 256.0


## The camera never moves: the whole court, centred, between the life panels and the spell menus.
func _world_xform() -> Transform2D:
	var origin := Vector2((W - Data.ARENA_W * COURT_ZOOM) / 2.0, COURT_TOP)
	return Transform2D(0.0, Vector2(COURT_ZOOM, COURT_ZOOM), 0.0, origin)


func _draw() -> void:
	draw_rect(Rect2(0, 0, W, H), court()["bg"])
	if sim == null:
		_text(Vector2(0, H / 2.0), status_text, 18, Color(1, 1, 1, 0.7), HORIZONTAL_ALIGNMENT_CENTER, W)
		return
	var s := sim.s
	if s["phase"] == Sim.PH_MODE:
		_draw_modes(s)
		return
	if s["phase"] == Sim.PH_SELECT or s["players"].is_empty():
		_draw_select(s)
		return
	var f: int = s["frame"]
	draw_set_transform_matrix(_world_xform())
	_draw_floor(f)
	for c in s["cr"]:
		if c["st"] != Sim.CR_DEAD or Data.CARDS[c["card"]]["fx"] == Data.FX_RETURNS and not c["returned"]:
			_draw_portal(c, f)
	for i in 2:
		if not s["players"][i]["crystal"].is_empty():
			_draw_crystal(s["players"][i]["crystal"], i, f, s["players"][i])
	for sh in s.get("shards", []):
		_draw_shard(sh, f)
	for i in 2:
		_draw_podiums(s["players"][i], i, f)
	# Ground layer sorted by y, then flyers above.
	var ground := []
	var air := []
	for c in s["cr"]:
		(air if Data.CARDS[c["card"]]["fly"] else ground).append(c)
	var items := []
	for c in ground:
		items.append([c["y"], 0, c])
	for i in 2:
		items.append([s["players"][i]["y"], 1, i])
	items.sort_custom(func(x, y): return x[0] < y[0])
	for it in items:
		if it[1] == 0:
			_draw_creature(it[2], f)
		else:
			_draw_wizard(it[2], s["players"][it[2]], f)
	for c in air:
		_draw_creature(c, f)
	for sh in s["shots"]:
		_draw_shot(sh, f)
	for fx in s["fx"]:
		_draw_fx(fx, f)
	draw_set_transform(Vector2.ZERO)
	_draw_hud(s, f)
	if not s["banner"].is_empty():
		_draw_banner(s["banner"][0], f - s["banner"][1])
	if s["phase"] == Sim.PH_RESULT:
		_draw_result(s)


## Character `wiz`'s name and head art (a precon borrows one of the wizard heads).
static func wiz_name(wiz: int) -> String:
	var p := Data.precon(wiz)
	return p["name"] if not p.is_empty() else WIZ_NAMES[wiz % WIZ_NAMES.size()]


func _head_set(wiz: int) -> Dictionary:
	var p := Data.precon(wiz)
	if not p.is_empty():
		return _heads[maxi(CHAR_DIRS.find(p["head"]), 0)]
	return _heads[wiz % _heads.size()]


func _label(i: int, you := false) -> String:
	if i == cpu_player:
		return "CPU"
	if you and i == local_player:
		return "YOU"
	return "P%d" % (i + 1)


# --- Arena ---

func _draw_floor(f: int) -> void:
	var ct := court()
	draw_rect(Rect2(-500, -500, Data.ARENA_W + 1000, Data.ARENA_H + 1000), ct["wall"])
	var tile := 80
	for ty in ceili(Data.ARENA_H / float(tile)):
		for tx in ceili(Data.ARENA_W / float(tile)):
			var h := FMath.hash2(tx, ty)
			var c: Color = ct["a"] if (tx + ty) % 2 == 0 else ct["b"]
			c = c.lightened(float(h % 7) * 0.012)
			var r := Rect2(tx * tile, ty * tile, tile, tile).intersection(Rect2(0, 0, Data.ARENA_W, Data.ARENA_H))
			draw_rect(r, c)
			draw_rect(r, ct["edge"], false, 2.0)
			if h % 9 == 0 and r.size.x > 50 and r.size.y > 50:
				var o := r.position + Vector2(16 + h % 40, 16 + (h >> 6) % 40)
				var crack := Color(ct["edge"], ct["edge"].a * 1.7)
				draw_line(o, o + Vector2(16, 7), crack, 2.0)
				draw_line(o + Vector2(16, 7), o + Vector2(22, -5), crack, 2.0)
	# The court: each half washed in its owner's colour, court lines, and the net that burns
	# whoever crosses it.
	var net := Data.ARENA_W / 2.0
	var hh := float(Data.ARENA_H)
	draw_rect(Rect2(0, 0, net, hh), Color(P_COLORS[0], 0.08))
	draw_rect(Rect2(net, 0, net, hh), Color(P_COLORS[1], 0.08))
	var line: Color = ct["line"]
	for side in 2:
		var x0 := 0.0 if side == 0 else net
		var inner := Rect2(x0 + 60, 60, net - 120, hh - 120)
		draw_rect(inner, line, false, 3.0)
		var sx := x0 + net * (0.45 if side == 0 else 0.55)
		draw_line(Vector2(sx, 60), Vector2(sx, hh - 60), line, 2.0)
		draw_line(Vector2(x0 + 60 if side == 0 else sx, hh / 2), Vector2(sx if side == 0 else x0 + net - 60, hh / 2), line, 2.0)
	var pulse := 0.55 + 0.25 * sin(f * 0.08)
	var glow: Color = ct["glow"]
	var core: Color = ct["net"]
	draw_rect(Rect2(net - 10, 0, 20, hh), Color(glow, 0.22 * pulse))
	draw_line(Vector2(net, 0), Vector2(net, hh), Color(core, 0.95), 4.0)
	draw_line(Vector2(net, 0), Vector2(net, hh), Color(glow, 0.5 * pulse), 9.0)
	for k in int(hh / 30):
		var y := k * 30.0 + fmod(f * 0.6, 30.0)
		draw_line(Vector2(net - 8, y), Vector2(net + 8, y + 10), Color(core.lerp(glow, 0.4), 0.45 * pulse), 2.0)
	var arena := Rect2(0, 0, Data.ARENA_W, Data.ARENA_H)
	draw_rect(arena.grow(12), ct["rim"], false, 8.0)
	draw_rect(arena.grow(3), Color(ct["rim"].lightened(0.25), 0.7), false, 2.0)


## A creature's summoning portal: where it was summoned, and where it re-forms after each fight.
func _draw_portal(c: Dictionary, f: int) -> void:
	var cd: Dictionary = Data.CARDS[c["card"]]
	var col: Color = MANA_COLORS[cd["c"]]
	var pc := Vector2(c["px"], c["py"]) / float(Sim.ONE)
	var active: bool = c["st"] == Sim.CR_FORM or c["st"] == Sim.CR_VANISH
	var r: float = 30.0 + 6.0 * cd["size"]
	draw_set_transform_matrix(_world_xform() * Transform2D(0.0, Vector2(1, 0.5), 0.0, pc))
	draw_circle(Vector2.ZERO, r, Color(col, 0.22 if active else 0.12))
	draw_arc(Vector2.ZERO, r, 0, TAU, 32, Color(col, 0.9 if active else 0.55), 3.0)
	draw_arc(Vector2.ZERO, r * 0.7, f * 0.05, f * 0.05 + PI * 1.2, 20, Color(col, 0.6), 2.0)
	draw_arc(Vector2.ZERO, r * 0.7, f * 0.05 + PI, f * 0.05 + PI * 2.2, 20, Color(col, 0.6), 2.0)
	draw_arc(Vector2.ZERO, r + 5, 0, TAU, 32, Color(P_COLORS[c["own"]], 0.5), 2.0)
	draw_set_transform_matrix(_world_xform())


## A large mana crystal: a tall faceted gem floating over a glow, ringed in its owner's colour.
func _draw_crystal(at: Array, i: int, f: int, owner := {}) -> void:
	var c := Vector2(at[0], at[1]) / float(Sim.ONE)
	var bob := sin(f * 0.07) * 4.0
	draw_set_transform_matrix(_world_xform() * Transform2D(0.0, Vector2(1, 0.45), 0.0, c + Vector2(0, 14)))
	draw_circle(Vector2.ZERO, 30, Color(1.0, 0.9, 0.5, 0.18 + 0.08 * sin(f * 0.1)))
	draw_arc(Vector2.ZERO, 34, 0, TAU, 32, Color(P_COLORS[i], 0.7), 2.0)
	draw_circle(Vector2.ZERO, 14, Color(0, 0, 0, 0.3))
	draw_set_transform_matrix(_world_xform())
	var p := c + Vector2(0, -26 + bob)
	var top := p + Vector2(0, -26)
	var bot := p + Vector2(0, 22)
	var l := p + Vector2(-14, -4)
	var r := p + Vector2(14, -4)
	draw_circle(p, 34, Color(1.0, 0.95, 0.7, 0.12))
	draw_colored_polygon(PackedVector2Array([top, r, bot, l]), Color(1.0, 0.88, 0.45))
	draw_colored_polygon(PackedVector2Array([top, p + Vector2(0, -4), bot, l]), Color(1.0, 0.97, 0.8))
	draw_polyline(PackedVector2Array([top, r, bot, l, top]), Color(0.55, 0.4, 0.15), 2.0)
	draw_line(l, r, Color(0.6, 0.45, 0.2, 0.7), 1.5)
	var glint := fmod(f * 0.03, 1.0)
	draw_circle(top.lerp(bot, glint), 3.0, Color(1, 1, 1, 0.8 * (1.0 - glint)))
	if at.size() > 3 and not owner.is_empty() and int(at[2]) < owner["lines"].size():
		# The colour it will give: a gem of that mana in its heart; once punched, a crack.
		var mc: Color = MANA_COLORS[owner["lines"][int(at[2])]]
		draw_colored_polygon(PackedVector2Array([p + Vector2(0, -14), p + Vector2(8, -2), p + Vector2(0, 12), p + Vector2(-8, -2)]), mc)
		draw_polyline(PackedVector2Array([p + Vector2(0, -14), p + Vector2(8, -2), p + Vector2(0, 12), p + Vector2(-8, -2), p + Vector2(0, -14)]), Color(0, 0, 0, 0.6), 1.5)
		if int(at[3]) != 0:
			draw_polyline(PackedVector2Array([top + Vector2(-3, 6), p + Vector2(4, -10), p + Vector2(-4, 2), p + Vector2(5, 14)]), Color(0.2, 0.1, 0.05, 0.9), 2.0)


## Wizard i's enchantment podiums along the top of their half (as in the original game): round
## stone pedestals glowing in the player's colour, each enchantment standing on one as a column of
## its mana colour with its symbol floating above and its name below.
func _draw_podiums(p: Dictionary, i: int, f: int) -> void:
	var pods: Array = Sim.podiums(p)
	for k in pods.size():
		var x: float = Data.PODIUM_X[k] if i == 0 else Data.ARENA_W - Data.PODIUM_X[k]
		var c := Vector2(x, Data.PODIUM_Y)
		var used: bool = pods[k][1] != null or pods[k][2]
		var pc: Color = MANA_COLORS[pods[k][0]]
		# The pedestal: a squashed stone drum with a glowing rim.
		draw_set_transform_matrix(_world_xform() * Transform2D(0.0, Vector2(1, 0.42), 0.0, c + Vector2(0, 6)))
		draw_circle(Vector2.ZERO, 26, Color(0, 0, 0, 0.35))
		draw_set_transform_matrix(_world_xform() * Transform2D(0.0, Vector2(1, 0.42), 0.0, c))
		draw_circle(Vector2.ZERO, 22, Color(0.32, 0.3, 0.36))
		draw_circle(Vector2.ZERO, 16, Color(pc.darkened(0.6), 0.9))
		draw_arc(Vector2.ZERO, 22, 0, TAU, 32, Color(pc, 0.9 if used else 0.5 + 0.12 * sin(f * 0.05 + k)), 3.0)
		draw_arc(Vector2.ZERO, 26, 0, TAU, 32, Color(P_COLORS[i], 0.5), 1.5)
		draw_set_transform_matrix(_world_xform())
		if not used:
			# Empty: its colour's symbol, faint, on the drum.
			_mana_symbol(c - Vector2(0, 2), pods[k][0], 6, 0.45)
			continue
		if pods[k][2]:
			# Taken by the enemy's Elvish Tranquility: a green seal of vines over the drum.
			var gc: Color = MANA_COLORS[Data.GREEN]
			for n in 3:
				var a := f * 0.03 + n * TAU / 3 + k
				draw_arc(c + Vector2(0, -6), 14 - n * 3, a, a + 2.4, 10, Color(gc.lightened(0.2), 0.8), 2.5)
			_mana_symbol(c + Vector2(0, -24 + sin(f * 0.08 + k) * 2), Data.GREEN, 8)
			_world_text(c + Vector2(-50, 24), "Elvish Tranquility", 9, Color(gc.lightened(0.3), 0.9), 100)
			continue
		var cd: Dictionary = Data.CARDS[pods[k][1][0]]
		var col: Color = MANA_COLORS[cd["c"]]
		if p.get("serene", 0) > 0:
			col = Color(0.55, 0.55, 0.6)  # Serenity: switched off for now, greyed out.
		# The enchantment standing on it: a flickering column of light.
		var h := 34.0 + 4.0 * sin(f * 0.12 + k)
		for n in 4:
			var w := 12.0 - n * 2.5
			draw_rect(Rect2(c + Vector2(-w, -h + n * 3), Vector2(w * 2, h - n * 3)), Color(col, 0.12 + n * 0.08))
		for n in 3:
			var a := f * 0.05 + n * TAU / 3 + k
			draw_circle(c + Vector2(cos(a) * 12, -h * 0.5 + sin(a * 1.3) * 10), 2.0, Color(col.lightened(0.5), 0.8))
		_mana_symbol(c + Vector2(0, -h - 10 + sin(f * 0.08 + k) * 2), cd["c"], 9)
		_world_text(c + Vector2(-50, 24), cd["n"], 9, Color(col.lightened(0.3), 0.9), 100)


## A mana shard from a dead creature: a small spinning gem of its colour, blinking out at the end.
func _draw_shard(sh: Array, f: int) -> void:
	if sh.size() > 4 and sh[4] == 2:
		# A placed large crystal (Untamed Wilds): drawn like the usual one, with its colour below.
		_draw_crystal([sh[0], sh[1]], sh[5], f)
		_mana_symbol(Vector2(sh[0], sh[1]) / float(Sim.ONE) + Vector2(0, 16), sh[2], 7)
		return
	var left: int = sh[3]
	if left < 120 and (f / 5) % 2 == 0:
		return
	var c := Vector2(sh[0], sh[1]) / float(Sim.ONE)
	if sh.size() > 6:
		# A death shard flying out of its creature: an arc out, then a smaller bounce to a stop.
		var t := clampf((Data.SHARD_LIFE - left) / float(Data.SHARD_FLY), 0.0, 1.0)
		if t < 1.0:
			var from := Vector2(sh[5], sh[6]) / float(Sim.ONE)
			var hop := 26.0 * absf(sin(PI * t / 0.65)) if t < 0.65 else 8.0 * absf(sin(PI * (t - 0.65) / 0.35))
			c = from.lerp(c, 1.0 - pow(1.0 - t, 2.0)) - Vector2(0, hop)
	var col: Color = MANA_COLORS[sh[2]]
	var ph: int = sh[0] + sh[1]
	var bob := sin(f * 0.1 + ph) * 2.5
	var w := 6.0 * absf(cos(f * 0.06 + ph))  # Spinning.
	draw_set_transform_matrix(_world_xform() * Transform2D(0.0, Vector2(1, 0.45), 0.0, c + Vector2(0, 4)))
	draw_circle(Vector2.ZERO, 12, Color(col, 0.22))
	draw_set_transform_matrix(_world_xform())
	var p := c + Vector2(0, -12 + bob)
	draw_circle(p, 10, Color(col, 0.18))
	var pts := PackedVector2Array([p + Vector2(0, -9), p + Vector2(w + 1, 0), p + Vector2(0, 9), p + Vector2(-w - 1, 0)])
	draw_colored_polygon(pts, col.lightened(0.25))
	pts.append(pts[0])
	draw_polyline(pts, Color(1, 1, 1, 0.8), 1.5)


# --- Wizards ---

func _wiz_color(p: Dictionary) -> Color:
	for k in Data.COLOR_COUNT:
		if (p["colors"] >> k) & 1:
			return MANA_COLORS[k]
	return Color.WHITE


func _head_tex(p: Dictionary, a: int) -> Array:
	var set: Dictionary = _head_set(p["wiz"])
	if p["st"] in [Sim.ST_STUN, Sim.ST_DEAD]:
		return [set["hit"], false]
	if p["cast"] >= 0 and p["cast_t"] > p["cast_len"] - 8:
		return [set["roar"], false]
	var oct := ((a + 16) & 255) / 32
	return [[set["e"], set["se"], set["s"], set["se"], set["e"], set["ne"], set["n"], set["ne"]][oct], oct >= 3 and oct <= 5]


func _draw_tex(tex: Texture2D, pos: Vector2, scale: float, rot := 0.0, flip := false, mod := Color.WHITE) -> void:
	var sx := -scale if flip else scale
	draw_set_transform_matrix(_world_xform() * Transform2D(rot, Vector2(sx, scale), 0.0, pos))
	draw_texture(tex, -tex.get_size() * 0.5, mod)
	draw_set_transform_matrix(_world_xform())


func _shadow(c: Vector2, r: float, alpha := 0.35) -> void:
	draw_set_transform_matrix(_world_xform() * Transform2D(0.0, Vector2(1, 0.45), 0.0, c))
	draw_circle(Vector2.ZERO, r, Color(0, 0, 0, alpha))
	draw_set_transform_matrix(_world_xform())


func _draw_wizard(i: int, p: Dictionary, f: int) -> void:
	var st: int = p["st"]
	var g := _pos(p)
	var lift := 26.0 + sin(f * 0.07 + i * 2.0) * 3.0
	if st == Sim.ST_DEAD:
		lift = maxf(4.0, 26.0 - p["st_t"] * 0.6)
	var c := g - Vector2(0, lift)
	var face := _angle(p["face"])
	var fwd := Vector2.from_angle(face)
	var right := Vector2(-fwd.y, fwd.x)
	var col := _wiz_color(p)
	var alpha := 1.0
	if p["inv"] > 0 and st != Sim.ST_DODGE and (f / 3) % 2 == 0:
		alpha = 0.55
	var hand_mod := Color(Color.WHITE.lerp(col, 0.45), alpha)
	var head_mod := Color(1, 1, 1, alpha)
	if p["hurt"] > 0:
		head_mod = Color(1.8, 1.2, 1.2, alpha)
	if p["frozen"] > 0 or p.get("stretch", 0) > 0:
		hand_mod = Color(0.6, 0.85, 1.4, alpha)
		head_mod = Color(0.6, 0.85, 1.4, alpha)

	# Ring on the floor in the player's colour.
	_shadow(g, 30)
	draw_set_transform_matrix(_world_xform() * Transform2D(0.0, Vector2(1, 0.45), 0.0, g))
	draw_arc(Vector2.ZERO, 34, 0, TAU, 32, Color(P_COLORS[i], 0.8 * alpha), 3.0)
	draw_set_transform_matrix(_world_xform())

	if st == Sim.ST_DODGE:
		var v := Vector2(p["dvx"], p["dvy"]).normalized()
		for k in 4:
			draw_circle(c - v * (k + 1) * 14.0, 20.0 - k * 4.0, Color(col, 0.18 - k * 0.04))

	# Hands: [texture, offset (fwd, side), rotation, flip].
	var bob := sin(f * 0.11 + i * 2.0) * 2.0
	var hands := []
	match st:
		Sim.ST_ATTACK:
			var t: int = p["st_t"]
			var k: float = clampf(float(t) / Data.ATTACK_HIT_AT, 0.0, 1.0) if t <= Data.ATTACK_HIT_AT else clampf(1.0 - float(t - Data.ATTACK_HIT_AT) / 12.0, 0.0, 1.0)
			hands = [["open", Vector2(4, -34), 0.0, false], [("punch_hit" if p["hit"] and t >= Data.ATTACK_HIT_AT else "punch"), Vector2(10 + 44 * k, 26 - 22 * k), face, false]]
		Sim.ST_BLOCK:
			hands = [["hold_l", Vector2(28, -16), 0.0, false], ["hold_r", Vector2(28, 16), 0.0, false]]
		Sim.ST_DODGE:
			hands = [["fist", Vector2(-16, -32), 0.0, false], ["fist", Vector2(-16, 32), 0.0, false]]
		Sim.ST_STUN, Sim.ST_DEAD:
			hands = [["open", Vector2(-8, -42), 0.4, false], ["open", Vector2(-8, 42), -0.4, true]]
		_:
			hands = [["open", Vector2(4, -36 - bob), 0.0, false], ["open", Vector2(4, 36 + bob), 0.0, true]]
	if p["cast"] >= 0 and st != Sim.ST_STUN:
		# Casting: both hands come up over the head and shake as the spell charges.
		var up: float = clampf(p["cast_t"] / 8.0, 0.0, 1.0)
		var k: float = p["cast_t"] / float(maxi(p["cast_len"], 1))
		var shake := sin(f * 0.9) * 2.0 * k
		hands = [["reach_l", Vector2(4 + 22 * up, -36 + 14 * up + shake), 0.0, false], ["reach_r", Vector2(4 + 22 * up, 36 - 14 * up - shake), 0.0, false]]
	if st == Sim.ST_DEAD:
		head_mod.a = clampf(1.0 - p["st_t"] / 90.0, 0.25, 1.0)
		hand_mod.a = head_mod.a

	var gen_sprite := str(Data.precon(p["wiz"]).get("sprite", ""))
	if gen_sprite != "" and _duelyst.get("units", {}).has(gen_sprite) and _duelyst_sheet(gen_sprite) != null:
		# A Duelyst general: its own animated sprite instead of a head and hands.
		_draw_general(p, g, gen_sprite, f, head_mod)
	else:
		var behind := fwd.y < -0.2
		if behind:
			_draw_hands(hands, c, fwd, right, hand_mod)
		var ht: Array = _head_tex(p, p["face"])
		_draw_tex(ht[0], c, HEAD_SCALE, 0.0, ht[1], head_mod)
		if not behind:
			_draw_hands(hands, c, fwd, right, hand_mod)
		_draw_item_glows(p, hands, c, fwd, right, f)

	if p["cast"] >= 0:
		var cd: Dictionary = Data.CARDS[p["cast"]]
		var mc: Color = MANA_COLORS[cd["c"]]
		var k: float = p["cast_t"] / float(maxi(p["cast_len"], 1))
		draw_arc(c, 50 - 12 * k, f * 0.2, f * 0.2 + TAU * k, 32, Color(mc, 0.9), 4.0)
		draw_circle(c + fwd * 34, 6 + 10 * k, Color(mc, 0.35))
		_world_text(c + Vector2(-90, -66), cd["n"], 14, mc, 180)
	if st == Sim.ST_BLOCK:
		draw_arc(c, 52, face - 1.1, face + 1.1, 24, Color("ffe9a8", 0.75), 4.0)
	if p.get("aura", 0) > 0:
		# Aura: a blue ring with how much is left.
		draw_arc(c, 48, 0, TAU, 36, Color(0.45, 0.8, 1.0, 0.55 + 0.2 * sin(f * 0.2)), 3.0)
		_world_text(c + Vector2(30, -50), "+%d" % p["aura"], 12, Color(0.6, 0.88, 1.0), 40)
	if p["shield"] > 0:
		var a := 0.35 + 0.15 * sin(f * 0.3)
		if p["shield"] < 60 and (f / 4) % 2 == 0:
			a *= 0.4
		draw_circle(c, 56, Color(1.0, 0.95, 0.7, a * 0.35))
		draw_arc(c, 56, 0, TAU, 40, Color(1.0, 0.95, 0.7, a + 0.3), 3.0)
	if p["frozen"] > 0:
		for k in 6:
			var a := k * TAU / 6 + 0.3
			draw_line(c + Vector2.from_angle(a) * 24, c + Vector2.from_angle(a) * 50, Color(0.75, 0.92, 1.0, 0.8), 4.0)
		draw_arc(c, 46, 0, TAU, 6, Color(0.75, 0.92, 1.0, 0.7), 3.0)
	if p.get("stretch", 0) > 0:
		# Time Stretch: a clock face round the wizard, its hand sweeping out the time left.
		var left: float = p["stretch"] / 600.0
		draw_arc(c, 50, 0, TAU, 40, Color(0.55, 0.75, 1.0, 0.6), 3.0)
		draw_arc(c, 44, -PI / 2, -PI / 2 + TAU * left, 32, Color(0.75, 0.9, 1.0, 0.85), 5.0)
		draw_line(c, c + Vector2.from_angle(-PI / 2 + TAU * left) * 40, Color(0.85, 0.95, 1.0, 0.9), 3.0)
	_world_text(c + Vector2(-40, -74 if p["cast"] < 0 else -90), _label(i), 13, Color(P_COLORS[i], 0.9 * alpha), 80)
	var ft: Array = p.get("feat", [])
	if not ft.is_empty():
		# Irencrag Feat: the time left, and whether its one spell is still to come.
		var left: float = int(ft[0]) / float(Data.FEAT_FRAMES)
		draw_arc(c, 48, -PI / 2, -PI / 2 + TAU * left, 32, Color(MANA_COLORS[Data.RED], 0.85), 4.0)
		_world_text(c + Vector2(-70, 52), "Feat %.1f s%s" % [int(ft[0]) / 60.0, " - 1 spell" if int(ft[3]) > 0 else " - locked"], 12, Color(MANA_COLORS[Data.RED], 0.95), 140)
	var en_last: Array = p.get("en_last", [])
	if not en_last.is_empty() and sim.s["frame"] - int(en_last[1]) < 100:
		# A card was just enabled: its name rises over the wizard.
		var k_en: float = (sim.s["frame"] - int(en_last[1])) / 100.0
		_world_text(c + Vector2(-90, -108 - 20 * k_en), "Enabled: " + str(Data.CARDS[en_last[0]]["n"]), 13, Color(ENABLED_COLOR, 1.0 - k_en), 180)


## A Duelyst general's portrait on the screen (select screen, life panel): its idle animation, feet
## at `feet`. False if character wiz isn't a general (draw its head instead).
func _general_portrait(wiz: int, feet: Vector2, sc: float, f: int, flip := false) -> bool:
	var unit := str(Data.precon(wiz).get("sprite", ""))
	if unit == "" or not _duelyst.get("units", {}).has(unit) or _duelyst_sheet(unit) == null:
		return false
	var a: Dictionary = _duelyst["units"][unit].get("idle", _duelyst["units"][unit].values()[0])
	var rects: Array = a["rects"]
	var per := maxi(1, int(round(60.0 / maxf(float(a["fps"]), 1.0))))
	var r: Array = rects[(f / per) % rects.size()]
	draw_set_transform_matrix(Transform2D(0.0, Vector2(-sc if flip else sc, sc), 0.0, feet))
	draw_texture_rect_region(_duelyst_sheet(unit), Rect2(-r[2] / 2.0, -r[3] * 0.9, r[2], r[3]), Rect2(r[0], r[1], r[2], r[3]))
	draw_set_transform_matrix(Transform2D.IDENTITY)
	return true


## A Duelyst general drawn as its sprite: attack while punching, death when down, run while dodging,
## else breathing / idle; it faces the way the wizard faces.
func _draw_general(p: Dictionary, g: Vector2, unit: String, f: int, mod: Color) -> void:
	var anims: Dictionary = _duelyst["units"][unit]
	var st: int = p["st"]
	var anim := "idle"
	var at: int = f
	# Some animations are fitted to how long the action really lasts: [frames into it, its length].
	var fit := [-1, 1]
	var since_cast: int = sim.s["frame"] - int(p.get("cast_end_f", -9999))
	match st:
		Sim.ST_ATTACK:
			anim = "attack"
			fit = [p["st_t"], Data.ATTACK_FRAMES]
		Sim.ST_DEAD:
			anim = "death"
			at = p["st_t"]
		Sim.ST_DODGE:
			anim = "run"
		Sim.ST_STUN:
			anim = "hit" if anims.has("hit") else "idle"
	if p["cast"] >= 0 and st != Sim.ST_STUN and st != Sim.ST_DEAD:
		# Casting: arms up (caststart), held while it charges (castloop).
		var start_len := mini(18, maxi(p["cast_len"] / 3, 1))
		if p["cast_t"] < start_len and anims.has("caststart"):
			anim = "caststart"
			fit = [p["cast_t"], start_len]
		elif anims.has("castloop"):
			anim = "castloop"
			at = p["cast_t"]
	elif since_cast >= 0 and since_cast < 24 and st != Sim.ST_DEAD and (anims.has("castend") or anims.has("cast")):
		# The release as it goes off.
		anim = "castend" if anims.has("castend") else "cast"
		fit = [since_cast, 24]
	if not anims.has(anim):
		anim = "idle"
	var a: Dictionary = anims[anim]
	var rects: Array = a["rects"]
	var per := maxi(1, int(round(60.0 / maxf(float(a["fps"]), 1.0))))
	var k := at / per
	if fit[0] >= 0:
		k = mini(fit[0] * rects.size() / maxi(fit[1], 1), rects.size() - 1)
	else:
		k = mini(k, rects.size() - 1) if anim == "death" else k % rects.size()
	var r: Array = rects[k]
	var left: bool = cos(_angle(p["face"])) < -0.05
	var sc := 1.45
	draw_set_transform_matrix(_world_xform() * Transform2D(0.0, Vector2(-sc if left else sc, sc), 0.0, g))
	draw_texture_rect_region(_duelyst_sheet(unit), Rect2(-r[2] / 2.0, -r[3] * 0.82, r[2], r[3]), Rect2(r[0], r[1], r[2], r[3]), mod)
	draw_set_transform_matrix(_world_xform())


## Equipment glows on the wizard: armor round the head, the weapon on the punching (right) fist,
## the shield on the other fist.
func _draw_item_glows(p: Dictionary, hands: Array, c: Vector2, fwd: Vector2, right: Vector2, f: int) -> void:
	var pulse := 0.6 + 0.4 * sin(f * 0.12)
	if not Sim.item_of(p, Data.FX_ARMOR).is_empty():
		draw_circle(c, 30, Color(0.7, 0.85, 1.0, 0.16 * pulse))
		draw_arc(c, 30, 0, TAU, 32, Color(0.75, 0.88, 1.0, 0.55 * pulse), 2.5)
	var spots := [[Data.FX_SHIELD_ITEM, 0, Color(1.0, 0.88, 0.4)], [Data.FX_WEAPON, 1, Color(1.0, 0.5, 0.2)]]
	for sp in spots:
		if Sim.item_of(p, sp[0]).is_empty() or hands.size() <= sp[1]:
			continue
		var off: Vector2 = hands[sp[1]][1] * BODY
		var pos := c + fwd * off.x + right * off.y
		draw_circle(pos, 14, Color(sp[2], 0.22 * pulse))
		draw_circle(pos, 9, Color(sp[2], 0.3 * pulse))
		draw_arc(pos, 14, 0, TAU, 20, Color(sp[2], 0.7 * pulse), 2.0)
	var arm := Sim.item_of(p, Data.FX_SHIELD_ITEM)
	if not arm.is_empty() and (Data.CARDS[arm[0]].get("arm", 0) or Data.CARDS[arm[0]].get("dwarf_arm", 0)):
		# Multani's Arm: its number in a badge over the wizard (bigger while guarding), with its
		# durability as pips under it.
		var big: bool = p["st"] == Sim.ST_BLOCK
		var r := 21.0 if big else 16.0
		var bc := c + Vector2(40, -46)
		draw_circle(bc, r + 2, Color(0, 0, 0, 0.75))
		draw_circle(bc, r, Color(0.12, 0.3, 0.1))
		draw_arc(bc, r, 0, TAU, 24, Color(0.6, 1.0, 0.45), 2.0)
		draw_string(_font, bc + Vector2(-r, r * 0.45), str(sim.shield_number(sim.s["players"].find(p))), HORIZONTAL_ALIGNMENT_CENTER, r * 2, 26 if big else 20, Color.WHITE)
		var dur: int = Data.CARDS[arm[0]].get("dur", 0)
		for n in dur:
			var pc := bc + Vector2((n - (dur - 1) / 2.0) * 11, r + 9)
			draw_circle(pc, 4.5, Color(0, 0, 0, 0.75))
			if n < arm[2]:
				draw_circle(pc, 3.5, Color(1.0, 0.85, 0.35))
			else:
				draw_arc(pc, 3.5, 0, TAU, 10, Color(1, 1, 1, 0.6), 1.2)


func _draw_hands(hands: Array, c: Vector2, fwd: Vector2, right: Vector2, mod: Color) -> void:
	for h in hands:
		var off: Vector2 = h[1] * BODY
		var pos := c + fwd * off.x + right * off.y
		_draw_tex(_hands[h[0]], pos, HAND_SCALE, h[2], h[3], mod)


# --- Creatures ---

func _creature_art(cd: Dictionary) -> Array:
	# A card with an Open Duelyst creature: that ("d:" + unit). Duelyst cards carry their own.
	if str(cd.get("sprite", "")) != "" and _duelyst.get("units", {}).has(cd["sprite"]) and _duelyst_sheet(str(cd["sprite"])) != null:
		return ["d:" + str(cd["sprite"]), 1.0, Color.WHITE]
	var cards: Dictionary = _duelyst.get("cards", {})
	for n in [cd["n"], cd.get("base_n", "")]:
		if cards.has(n) and _duelyst_sheet(str(cards[n])) != null:
			return ["d:" + str(cards[n]), 1.0, Color.WHITE]
	# For now (the user's call): every flyer is the green kaiju, everything else the grey skull head.
	return ["k_green", 0.95, Color.WHITE] if cd.get("fly", false) else ["w_grey", 1.0, Color.WHITE]


func _creature_art_by_card(cd: Dictionary) -> Array:
	if cd.has("art"):
		# A Creature Workshop creature: [sheet, scale, tint as html].
		return [cd["art"][0] if SHEETS.has(cd["art"][0]) else "k_green", cd["art"][1], Color(cd["art"][2])]
	if CREATURE_ART.has(cd["n"]):
		return CREATURE_ART[cd["n"]]
	if CREATURE_ART.has(cd.get("base_n", "")):
		return CREATURE_ART[cd["base_n"]]  # Final game: a renamed card keeps its sprite.
	return ["w_grey", 1.0, MANA_COLORS[cd["c"]]] if cd["size"] == 0 else ["k_green", 1.0, MANA_COLORS[cd["c"]]]


func _draw_creature(c: Dictionary, f: int) -> void:
	var cd: Dictionary = Data.CARDS[c["card"]]
	var art: Array = _creature_art(cd)
	var duel: bool = str(art[0]).begins_with("d:")
	if duel:
		_draw_creature_duelyst(c, f, cd, str(art[0]).substr(2))
		return
	var sheet: Array = SHEETS[art[0]]
	var kaiju: bool = art[0].begins_with("k_")
	var tex: Texture2D = _sheets[art[0]]
	var g := _pos(c)
	var fly: bool = cd["fly"]
	var st: int = c["st"]
	var t: int = c["st_t"]
	var base: float = art[1] * (KAIJU_SCALE if kaiju else WRESTLER_SCALE)
	var scale := base
	var mod: Color = art[2]
	var alpha := mod.a
	var lift := 0.0
	var lunge := Vector2.ZERO
	if st == Sim.CR_ATTACK and c["tgt"] < 0 and cd["fx"] != Data.FX_RANGED:
		# Leaping at a wizard: up in an arc over the windup, landing on the blow.
		var windup: int = Data.FIRST_STRIKE_WINDUP if sim.has_kw(c, Data.KW_FIRST_STRIKE) else Data.WINDUP
		if t <= windup:
			lift += sin(PI * t / float(windup)) * 34.0
			scale *= 1.0 + 0.18 * sin(PI * t / float(windup))
	if fly:
		lift = Data.FLY_HEIGHT + sin(f * 0.09 + c["id"]) * 5.0
		_shadow(g, 20.0 * scale, 0.28)
	else:
		_shadow(g, 18.0 * scale, 0.3)
	# Owner ring.
	draw_set_transform_matrix(_world_xform() * Transform2D(0.0, Vector2(1, 0.45), 0.0, g))
	draw_arc(Vector2.ZERO, 26.0 * scale, 0, TAU, 24, Color(P_COLORS[c["own"]], 0.55 if st != Sim.CR_DEAD else 0.15), 2.0)
	draw_set_transform_matrix(_world_xform())

	var frame: int
	if st == Sim.CR_DEAD:
		frame = KAIJU_DEAD if kaiju else WRESTLER_DEAD
		alpha *= clampf(1.0 - (t - 10) / 30.0, 0.0, 1.0) if not (cd["fx"] == Data.FX_RETURNS and not c["returned"]) else 0.6
	elif st == Sim.CR_ATTACK:
		var seq: Array = KAIJU_ATTACK if kaiju else WRESTLER_ATTACK
		frame = seq[mini(t * seq.size() / 30, seq.size() - 1)]
	elif st == Sim.CR_FIGHT:
		# Locked in combat: ROUND_PUNCHES punches per round, the damage at its end. Each punch lunges
		# at the foe and snaps back; the pair's brawl is drawn once, by the lower id.
		var seq: Array = KAIJU_ATTACK if kaiju else WRESTLER_ATTACK
		var punch_len: int = Data.ROUND_FRAMES / Data.ROUND_PUNCHES
		# The two trade punches half a beat apart.
		var beat: int = (t + (punch_len / 2 if c["id"] % 2 == 1 else 0)) % punch_len
		frame = seq[beat * seq.size() / punch_len]
		var foe: Dictionary = sim.find_creature(c["foe"])
		if not foe.is_empty():
			var to := _pos(foe) - g
			var dir := to.normalized() if to.length() > 0.1 else Vector2.RIGHT
			lunge = dir * sin(PI * beat / float(punch_len)) * 18.0
			lunge += Vector2(-dir.y, dir.x) * sin(f * 0.7 + c["id"]) * 1.5  # Jostling.
			if c["id"] < foe["id"]:
				_draw_brawl(g, _pos(foe), t, f, MANA_COLORS[cd["c"]], MANA_COLORS[Data.CARDS[foe["card"]]["c"]])
	elif st == Sim.CR_MOVE:
		var seq: Array = KAIJU_WALK if kaiju else WRESTLER_WALK
		frame = seq[(f / 6 + c["id"]) % seq.size()]
	else:
		frame = (KAIJU_WALK if kaiju else WRESTLER_WALK)[0]
	if st == Sim.CR_FORM:
		# Forming at the portal: grows out of a column of light.
		var k := clampf(t / float(maxi(c["form"], 1)), 0.0, 1.0)
		scale *= 0.4 + 0.6 * k
		alpha *= 0.3 + 0.7 * k
		var col: Color = MANA_COLORS[cd["c"]]
		draw_rect(Rect2(g + Vector2(-14, -90 * (1.0 - k) - 20), Vector2(28, 90 * (1.0 - k) + 20)), Color(col, 0.25 * (1.0 - k)))
		draw_arc(g, 30 + 20 * (1.0 - k), f * 0.25, f * 0.25 + TAU * 0.75, 24, Color(col, 0.8 * (1.0 - k) + 0.2), 3.0)
	elif st == Sim.CR_VANISH:
		# Dematerializing after a fight: thins out and drifts up into sparks.
		var k := clampf(t / float(Data.VANISH_FRAMES), 0.0, 1.0)
		scale *= 1.0 - 0.5 * k
		alpha *= 1.0 - k
		lift += 30.0 * k
		var col: Color = MANA_COLORS[cd["c"]]
		for n in 6:
			var a: float = n * TAU / 6 + c["id"]
			draw_circle(g + Vector2.from_angle(a) * 16.0 - Vector2(0, 50 * k + n * 4), 3.0, Color(col, 1.0 - k))
	if c["grow"] > 0:
		scale *= 1.25
		mod = mod * Color(0.85, 1.25, 0.85)
	if c["frozen"] > 0:
		mod = Color(0.6, 0.85, 1.5)
	var cw: int = sheet[1]
	var ch: int = sheet[2]
	var src := Rect2((frame % sheet[3]) * cw, (frame / sheet[3]) * ch, cw, ch)
	var rot: float = _angle(c["face"]) - sheet[4]
	var pos := g - Vector2(0, lift) + lunge
	if st == Sim.CR_MOVE and sim.has_kw(c, Data.KW_TRAMPLE):
		_draw_trample_dust(g, _angle(c["face"]), f, c["id"], scale)
	if sim.flies(c) and _wing != null:
		_draw_wings(pos, scale, f, c["id"], alpha)
	draw_set_transform_matrix(_world_xform() * Transform2D(rot, Vector2(scale, scale), 0.0, pos))
	draw_texture_rect_region(tex, Rect2(-cw / 2.0, -ch / 2.0, cw, ch), src, Color(mod.r, mod.g, mod.b, alpha))
	draw_set_transform_matrix(_world_xform())
	if st == Sim.CR_DEAD or st == Sim.CR_VANISH:
		return
	if int(c.get("stagger", 0)) > 0:
		# Hit by a spell: a flash ring as it reacts.
		var k: float = c["stagger"] / float(Data.SPELL_STAGGER)
		draw_arc(pos, 26.0 + 10.0 * (1.0 - k), 0, TAU, 24, Color(1, 1, 0.8, 0.8 * k), 3.0)
	# Power / toughness (toughness left after damage).
	var p: int = sim.power(c)
	var tough: int = sim.toughness(c)
	var left: int = tough - c["dmg"]
	var label := "%d/%d" % [p, left]
	var tc := Color.WHITE if left == tough else Color("ff8a7a")
	if p > c["p"]:
		tc = Color("9dff8a")
	var by := pos + Vector2(-30, 22.0 * base + 12)
	draw_rect(Rect2(by + Vector2(10, -11), Vector2(40, 14)), Color(MANA_DARK[cd["c"]], 0.85))
	draw_rect(Rect2(by + Vector2(10, -11), Vector2(40, 14)), Color(P_COLORS[c["own"]], 0.8), false, 1.5)
	draw_string(_font, by, label, HORIZONTAL_ALIGNMENT_CENTER, 60, 11, tc)
	_draw_role(sim.role_of(c), by + Vector2(58, -4), P_COLORS[c["own"]])
	_draw_counters(c, by)
	if c.get("dshield", false):
		# Divine shield: a shimmering golden bubble until the first hit pops it.
		var r := 30.0 * scale
		draw_circle(pos, r, Color(1.0, 0.9, 0.45, 0.10 + 0.04 * sin(f * 0.15)))
		draw_arc(pos, r, f * 0.05, f * 0.05 + TAU, 40, Color(1.0, 0.92, 0.55, 0.75), 2.0)
		draw_arc(pos, r - 3, -f * 0.07, -f * 0.07 + PI * 0.6, 16, Color(1, 1, 1, 0.6), 1.5)
	_draw_keywords(c, cd, by + Vector2(16, -24))


## The sheet of Open Duelyst unit u (loaded once), or null.
func _duelyst_sheet(u: String) -> Texture2D:
	if not _duelyst_tex.has(u):
		var path := "res://art/duelyst/%s.png" % u
		_duelyst_tex[u] = load(path) if ResourceLoader.exists(path) else null
	return _duelyst_tex[u]


## A Duelyst spell's animation from the pack (data/duelyst_frames.json "fx", art/duelyst/fx/), the
## spell card id in fx[4]: played once at 30 frames a second, centred on what it hit.
const DUELYST_FX_SCALE := 0.8


func _draw_duelyst_fx(fx: Array, age: int) -> void:
	var id: int = fx[4]
	if id < 0 or id >= Data.CARDS.size():
		return
	var name := str(Data.CARDS[id].get("spell_fx", ""))
	var anim: Dictionary = _duelyst.get("fx", {}).get(name, {})
	if anim.is_empty():
		return
	var key := "fx/" + name
	if not _duelyst_tex.has(key):
		var path := "res://art/duelyst/fx/%s.png" % name
		_duelyst_tex[key] = load(path) if ResourceLoader.exists(path) else null
	var tex: Texture2D = _duelyst_tex[key]
	var rects: Array = anim["rects"]
	var n := age / 2
	if tex == null or n >= rects.size():
		return
	var r: Array = rects[n]
	var size := Vector2(r[2], r[3]) * DUELYST_FX_SCALE
	draw_texture_rect_region(tex, Rect2(Vector2(fx[0], fx[1] - 20) - size / 2, size), Rect2(r[0], r[1], r[2], r[3]))


## A creature drawn with its Open Duelyst unit: idle / run / attack (also in a fight) / death,
## facing the way it walks (the sheets face right).
func _draw_creature_duelyst(c: Dictionary, f: int, cd: Dictionary, unit: String) -> void:
	var anims: Dictionary = _duelyst["units"][unit]
	var tex := _duelyst_sheet(unit)
	var g := _pos(c)
	var st: int = c["st"]
	var t: int = c["st_t"]
	var scale := DUELYST_SCALE
	var alpha := 1.0
	var lift := 0.0
	var lunge := Vector2.ZERO
	var anim := "idle"
	var at: int = f + c["id"] * 7  # Frames into a looping animation.
	match st:
		Sim.CR_MOVE:
			anim = "run"
		Sim.CR_ATTACK:
			anim = "attack"
			at = t
		Sim.CR_FIGHT:
			anim = "attack"
			var foe: Dictionary = sim.find_creature(c["foe"])
			if not foe.is_empty():
				var to := _pos(foe) - g
				var punch_len: int = Data.ROUND_FRAMES / Data.ROUND_PUNCHES
				var beat: int = (t + (punch_len / 2 if c["id"] % 2 == 1 else 0)) % punch_len
				lunge = (to.normalized() if to.length() > 0.1 else Vector2.RIGHT) * sin(PI * beat / float(punch_len)) * 14.0
				if c["id"] < foe["id"]:
					_draw_brawl(g, _pos(foe), t, f, MANA_COLORS[cd["c"]], MANA_COLORS[Data.CARDS[foe["card"]]["c"]])
		Sim.CR_DEAD:
			anim = "death"
			at = t
			alpha = clampf(1.0 - (t - 30) / 30.0, 0.0, 1.0)
		Sim.CR_FORM:
			var k := clampf(t / float(maxi(c["form"], 1)), 0.0, 1.0)
			scale *= 0.4 + 0.6 * k
			alpha = 0.3 + 0.7 * k
			var col: Color = MANA_COLORS[cd["c"]]
			draw_arc(g, 30 + 20 * (1.0 - k), f * 0.25, f * 0.25 + TAU * 0.75, 24, Color(col, 0.8 * (1.0 - k) + 0.2), 3.0)
		Sim.CR_VANISH:
			var k := clampf(t / float(Data.VANISH_FRAMES), 0.0, 1.0)
			alpha = 1.0 - k
			lift = 30.0 * k
	if not anims.has(anim):
		anim = "idle" if anims.has("idle") else str(anims.keys()[0])
	var a: Dictionary = anims[anim]
	var rects: Array = a["rects"]
	# Game frames per sheet frame from its speed (fps); death plays once and holds its last frame.
	var per := maxi(1, int(round(60.0 / maxf(float(a["fps"]), 1.0))))
	var k_frame := at / per
	if anim == "attack" and st == Sim.CR_FIGHT:
		# One swing per punch of the round (in step with the lunge).
		var punch_len: int = Data.ROUND_FRAMES / Data.ROUND_PUNCHES
		var beat: int = (t + (punch_len / 2 if c["id"] % 2 == 1 else 0)) % punch_len
		k_frame = mini(beat * rects.size() / punch_len, rects.size() - 1)
	elif anim == "attack":
		# Attacking a general: one swing per attack.
		k_frame = mini((t % Data.ATTACK_CYCLE) * rects.size() / Data.ATTACK_CYCLE, rects.size() - 1)
	else:
		k_frame = mini(k_frame, rects.size() - 1) if anim == "death" else k_frame % rects.size()
	var r: Array = rects[k_frame]
	if st == Sim.CR_DEAD or st == Sim.CR_VANISH:
		_shadow(g, 18.0 * scale, 0.3 * alpha)
	else:
		_shadow(g, 18.0 * scale, 0.3)
		draw_set_transform_matrix(_world_xform() * Transform2D(0.0, Vector2(1, 0.45), 0.0, g))
		draw_arc(Vector2.ZERO, 26.0 * scale, 0, TAU, 24, Color(P_COLORS[c["own"]], 0.55), 2.0)
		draw_set_transform_matrix(_world_xform())
	if sim.flies(c):
		lift += Data.FLY_HEIGHT + sin(f * 0.09 + c["id"]) * 5.0
	if st == Sim.CR_MOVE and sim.has_kw(c, Data.KW_TRAMPLE):
		_draw_trample_dust(g, _angle(c["face"]), f, c["id"], scale)
	var mod := Color.WHITE
	if c["grow"] > 0:
		scale *= 1.25
		mod = Color(0.85, 1.25, 0.85)
	if c["frozen"] > 0:
		mod = Color(0.6, 0.85, 1.5)
	var left: bool = cos(_angle(c["face"])) < -0.05
	var w: float = r[2]
	var h: float = r[3]
	# The unit stands on the bottom of its frame: anchor its feet at the creature's spot.
	var pos := g - Vector2(0, lift) + lunge
	draw_set_transform_matrix(_world_xform() * Transform2D(0.0, Vector2(-scale if left else scale, scale), 0.0, pos))
	draw_texture_rect_region(tex, Rect2(-w / 2.0, -h * 0.78, w, h), Rect2(r[0], r[1], r[2], r[3]), Color(mod.r, mod.g, mod.b, alpha))
	draw_set_transform_matrix(_world_xform())
	if st == Sim.CR_DEAD or st == Sim.CR_VANISH:
		return
	if int(c.get("stagger", 0)) > 0:
		# Hit by a spell: a flash ring as it reacts.
		var k: float = c["stagger"] / float(Data.SPELL_STAGGER)
		draw_arc(pos - Vector2(0, 20), 26.0 + 10.0 * (1.0 - k), 0, TAU, 24, Color(1, 1, 0.8, 0.8 * k), 3.0)
	var p: int = sim.power(c)
	var tough: int = sim.toughness(c)
	var hp_left: int = tough - c["dmg"]
	var label := "%d/%d" % [p, hp_left]
	var tc := Color.WHITE if hp_left == tough else Color("ff8a7a")
	if p > c["p"]:
		tc = Color("9dff8a")
	var by := g - Vector2(0, lift) + Vector2(-30, 34)
	draw_rect(Rect2(by + Vector2(10, -11), Vector2(40, 14)), Color(MANA_DARK[cd["c"]], 0.85))
	draw_rect(Rect2(by + Vector2(10, -11), Vector2(40, 14)), Color(P_COLORS[c["own"]], 0.8), false, 1.5)
	draw_string(_font, by, label, HORIZONTAL_ALIGNMENT_CENTER, 60, 11, tc)
	_draw_role(sim.role_of(c), by + Vector2(58, -4), P_COLORS[c["own"]])
	_draw_counters(c, by)
	if c.get("dshield", false):
		var rr := 30.0 * scale
		draw_circle(pos - Vector2(0, 20), rr, Color(1.0, 0.9, 0.45, 0.10 + 0.04 * sin(f * 0.15)))
		draw_arc(pos - Vector2(0, 20), rr, f * 0.05, f * 0.05 + TAU, 40, Color(1.0, 0.92, 0.55, 0.75), 2.0)
	_draw_keywords(c, cd, by + Vector2(16, -24))


## Counters on a creature: a small round badge left of its power / toughness ("+3", or "-2" for
## -1/-1 counters).
func _draw_counters(c: Dictionary, by: Vector2) -> void:
	var n: int = c.get("ctr", 0)
	if n == 0:
		return
	var at := by + Vector2(2, -4)
	var col := Color("3fae4a") if n > 0 else Color("8a3a8a")
	draw_circle(at, 8.0, col)
	draw_arc(at, 8.0, 0, TAU, 16, Color(0, 0, 0, 0.7), 1.5)
	draw_string(_font, at + Vector2(-12, 4), ("+%d" if n > 0 else "%d") % n, HORIZONTAL_ALIGNMENT_CENTER, 24, 10, Color.WHITE)


## Two creatures locked in a fight: a dust cloud swirling between them, a spark at each punch, and
## a flash when a round's damage lands (every ROUND_FRAMES).
func _draw_brawl(a: Vector2, b: Vector2, t: int, f: int, ca: Color, cb: Color) -> void:
	var mid := (a + b) * 0.5
	for n in 7:
		var ang := f * 0.08 + n * TAU / 7
		var r := 22.0 + 8.0 * sin(f * 0.13 + n)
		draw_circle(mid + Vector2(cos(ang) * r * 1.6, sin(ang) * r * 0.7 + 6), 10.0 + 3.0 * sin(f * 0.2 + n), Color(0.8, 0.72, 0.58, 0.3))
	var punch_len: int = Data.ROUND_FRAMES / Data.ROUND_PUNCHES
	var half: int = punch_len / 2
	for side in 2:
		# Each fighter's punch lands at the top of its lunge.
		var age: int = (t + (half if side == 1 else 0)) % punch_len - half
		if age >= 0 and age < 6:
			var at := mid + (a - b).normalized() * (6.0 if side == 0 else -6.0) - Vector2(0, 18)
			var col: Color = ca if side == 0 else cb
			var k := age / 6.0
			for ray in 6:
				var d := Vector2.from_angle(ray * TAU / 6 + f * 0.3)
				draw_line(at + d * 6.0, at + d * (16.0 + 16.0 * k), Color(1.0, 0.95, 0.7, 1.0 - k), 4.0)
			draw_circle(at, 10.0 * (1.0 - k), Color(col.lightened(0.5), 1.0 - k))
			draw_circle(at, 5.0 * (1.0 - k), Color(1, 1, 1, 1.0 - k))
	var since: int = t % Data.ROUND_FRAMES
	if t >= Data.ROUND_FRAMES and since < 12:
		# The round's damage lands.
		var k := since / 12.0
		draw_arc(mid - Vector2(0, 14), 18.0 + 44.0 * k, 0, TAU, 32, Color(1.0, 0.85, 0.4, 1.0 - k), 6.0)
		draw_circle(mid - Vector2(0, 14), 20.0 * (1.0 - k), Color(1, 1, 1, 0.85 * (1.0 - k)))


## Two flapping wings behind a flyer at pos (art/fx/wing.png, mirrored for the left one).
func _draw_wings(pos: Vector2, scale: float, f: int, seed: int, alpha: float) -> void:
	var flap := sin(f * 0.25 + seed) * 0.35
	var k := 0.26 * scale
	for side in [-1.0, 1.0]:
		# The wing's shoulder is at (10, 70) in the image; it sits just above the body's middle.
		var xf := Transform2D(side * (0.25 + flap) * -1.0, Vector2(side * k, k), 0.0, pos + Vector2(side * 6.0 * scale, -10.0 * scale))
		draw_set_transform_matrix(_world_xform() * xf)
		draw_texture_rect(_wing, Rect2(-10, -70, 128, 96), false, Color(1, 1, 1, 0.9 * alpha))
	draw_set_transform_matrix(_world_xform())


## Trample: dust kicked up behind a trampler as it walks (`ang` is the way it faces).
func _draw_trample_dust(g: Vector2, ang: float, f: int, seed: int, scale: float) -> void:
	var back := -Vector2.from_angle(ang)
	for n in 4:
		var life := float((f + n * 6 + seed) % 24) / 24.0
		var at := g + back * (14.0 + 26.0 * life) * scale + Vector2(sin(n * 2.3 + seed) * 8.0, 4.0 - 8.0 * life)
		draw_circle(at, (4.0 + 6.0 * life) * scale * 0.6, Color(0.75, 0.66, 0.52, 0.45 * (1.0 - life)))


## A row of small keyword icons above a creature's P/T: trample, first strike, lifelink,
## regenerate, grow (Rushwood Elemental). Flying (wings) and divine shield (a bubble) show on the body.
func _draw_keywords(c: Dictionary, cd: Dictionary, at: Vector2) -> void:
	var icons := []
	if sim.has_kw(c, Data.KW_TRAMPLE):
		icons.append("trample")
	if sim.has_kw(c, Data.KW_FIRST_STRIKE) or sim.has_kw(c, Data.KW_DOUBLE_STRIKE):
		icons.append("strike")
	if sim.has_kw(c, Data.KW_LIFESTEAL):
		icons.append("lifelink")
	if cd.get("regen", 0) > 0 or c.get("tregen", 0) > 0 or c.get("regen_charge", 0) > 0 or cd.has("regen_pay"):
		icons.append("regen")
	if cd["fx"] == Data.FX_RESPAWN_GROW:
		icons.append("grow")
	for n in icons.size():
		var p := at + Vector2(n * 13.0, 0)
		draw_circle(p, 6.0, Color(0.05, 0.04, 0.07, 0.85))
		draw_arc(p, 6.0, 0, TAU, 16, Color(1, 1, 1, 0.5), 1.0)
		match icons[n]:
			"trample":
				# Two chevrons, charging forward.
				for dx in [-2.5, 1.5]:
					draw_polyline(PackedVector2Array([p + Vector2(dx - 1.5, -3), p + Vector2(dx + 1.5, 0), p + Vector2(dx - 1.5, 3)]), Color("ffb060"), 1.5)
			"strike":
				# A sword: blade up, a crossguard.
				draw_line(p + Vector2(0, 4), p + Vector2(0, -4), Color(0.9, 0.92, 1.0), 1.5)
				draw_line(p + Vector2(-2.5, 1.5), p + Vector2(2.5, 1.5), Color(0.85, 0.7, 0.3), 1.5)
			"lifelink":
				# A heart.
				draw_circle(p + Vector2(-1.6, -1.0), 1.9, Color("ff5a7a"))
				draw_circle(p + Vector2(1.6, -1.0), 1.9, Color("ff5a7a"))
				draw_colored_polygon(PackedVector2Array([p + Vector2(-3.4, -0.4), p + Vector2(3.4, -0.4), p + Vector2(0, 3.6)]), Color("ff5a7a"))
			"regen":
				# A circular arrow.
				draw_arc(p, 3.2, -PI * 0.2, PI * 1.4, 12, Color("7dff9a"), 1.5)
				var tip := p + Vector2.from_angle(-PI * 0.2) * 3.2
				draw_colored_polygon(PackedVector2Array([tip + Vector2(-2.2, -0.6), tip + Vector2(1.4, -1.6), tip + Vector2(0.6, 2.0)]), Color("7dff9a"))
			"grow":
				# A leaf.
				draw_colored_polygon(PackedVector2Array([p + Vector2(-3, 3), p + Vector2(-1, -2), p + Vector2(3, -3), p + Vector2(1, 2)]), Color("6fd36a"))
				draw_line(p + Vector2(-3, 3), p + Vector2(2, -2), Color(0.1, 0.3, 0.1), 1.0)


## A small role marker beside a creature's P/T: a shield for defenders, a flag for backliners.
func _draw_role(role: int, at: Vector2, col: Color) -> void:
	match role:
		Data.DEFENDER:
			var pts := PackedVector2Array([at + Vector2(-5, -6), at + Vector2(5, -6), at + Vector2(5, 0), at + Vector2(0, 6), at + Vector2(-5, 0)])
			draw_colored_polygon(pts, Color(0.85, 0.85, 0.9))
			pts.append(pts[0])
			draw_polyline(pts, col, 1.5)
		Data.BACKLINE:
			draw_line(at + Vector2(-3, 7), at + Vector2(-3, -7), Color(0.9, 0.9, 0.9), 1.5)
			draw_colored_polygon(PackedVector2Array([at + Vector2(-3, -7), at + Vector2(6, -4), at + Vector2(-3, -1)]), col)


# --- Shots and effects ---

func _draw_shot(sh: Dictionary, f: int) -> void:
	if sh.get("wait", 0) > 0:
		return  # Not launched yet.
	var c := _pos(sh) - Vector2(0, 22)
	var v := Vector2(sh["vx"], sh["vy"]) / float(Sim.ONE)
	match sh["kind"]:
		Sim.SHOT_MISSILE:
			# A small fiery dart with a smoky trail.
			for k in 4:
				draw_circle(c - v * (k + 1) * 1.6, 5.0 - k, Color(1.0, 0.55 - k * 0.1, 0.15, 0.55 - k * 0.12))
			draw_line(c - v.normalized() * 8.0, c + v.normalized() * 6.0, Color(1.0, 0.85, 0.4), 5.0)
			draw_circle(c, 3.5, Color(1.0, 0.97, 0.8))
		Sim.SHOT_BOLT:
			var tail := c - v * 3.5
			draw_line(tail, c, Color(1.0, 0.9, 0.3, 0.3), 14.0)
			var mid := (tail + c) * 0.5 + Vector2(-v.y, v.x).normalized() * (6.0 if (f / 2) % 2 == 0 else -6.0)
			draw_line(tail, mid, Color(1.0, 0.95, 0.6), 4.0)
			draw_line(mid, c, Color(1.0, 0.95, 0.6), 4.0)
			draw_circle(c, 6, Color.WHITE)
		Sim.SHOT_FIREBALL:
			for k in 5:
				draw_circle(c - v * k * 2.5, 18.0 - k * 3.0, Color(1.0, 0.45 + k * 0.08, 0.1, 0.5 - k * 0.08))
			draw_circle(c, 13, Color(1.0, 0.75, 0.3))
			draw_circle(c, 7, Color(1.0, 0.95, 0.7))
		_:
			draw_circle(c, 7, Color(0.5, 0.8, 1.0, 0.4))
			draw_circle(c, 4, Color(0.85, 0.95, 1.0))


func _draw_fx(fx: Array, f: int) -> void:
	var age := f - int(fx[2])
	if fx[3] == Sim.FX_DUELYST:
		_draw_duelyst_fx(fx, age)
		return
	if age > Sim.FX_LIFE:
		return  # Kept a little longer behind a Duelyst spell's animation.
	var k := age / float(Sim.FX_LIFE)
	var c := Vector2(fx[0], fx[1] - 20)
	var col: Color = MANA_COLORS[fx[4]] if fx[4] >= 0 else Color("ffe27a")
	match fx[3]:
		Sim.FX_HIT:
			if age > 14:
				return
			var r := 22.0 * (0.4 + age / 14.0)
			for n in 8:
				var a := n * TAU / 8 + float(FMath.hash2(int(fx[2]), n) % 100) * 0.01
				draw_line(c + Vector2.from_angle(a) * r * 0.4, c + Vector2.from_angle(a) * r * (1.4 if n % 2 == 0 else 1.0), Color(1, 0.9, 0.5, 1.0 - age / 14.0), 2.5)
		Sim.FX_BLOCK:
			draw_arc(c, 14.0 + 26.0 * k, 0, TAU, 24, Color(1.0, 0.95, 0.7, 1.0 - k), 3.0)
		Sim.FX_CAST:
			draw_arc(c, 20.0 + 30.0 * k, 0, TAU, 24, Color(col, 1.0 - k), 3.0)
		Sim.FX_SUMMON:
			for n in 6:
				var a := n * TAU / 6 + k * 3.0
				draw_circle(c + Vector2.from_angle(a) * (40.0 * (1.0 - k)), 4.0, Color(col, 1.0 - k))
			draw_arc(c + Vector2(0, 20), 40.0 * k, 0, TAU, 24, Color(col, 1.0 - k), 3.0)
		Sim.FX_DEATH:
			for n in 6:
				var a := n * TAU / 6 + 0.4
				draw_circle(c + Vector2.from_angle(a) * 30.0 * k - Vector2(0, 20 * k), 6.0 * (1.0 - k), Color(col.darkened(0.3), 1.0 - k))
		Sim.FX_ORB:
			draw_arc(c, 10.0 + 30.0 * k, 0, TAU, 24, Color(1.0, 0.95, 0.7, 1.0 - k), 3.0)
			_world_text(c + Vector2(-20, -10 - 24 * k), "+1", 14, Color(1.0, 0.95, 0.7, 1.0 - k), 40)
		Sim.FX_MANA:
			for n in 5:
				var a := n * TAU / 5 + k * 2.0
				draw_circle(c + Vector2.from_angle(a) * 26.0 - Vector2(0, 30 * k), 5.0, Color(1.0, 0.95, 0.7, 1.0 - k))
		Sim.FX_HEAL:
			for n in 5:
				var x := -24.0 + n * 12.0
				var y := -50.0 * k - (n % 2) * 10.0
				var p := c + Vector2(x, y + 10)
				draw_line(p - Vector2(5, 0), p + Vector2(5, 0), Color(col, 1.0 - k), 3.0)
				draw_line(p - Vector2(0, 5), p + Vector2(0, 5), Color(col, 1.0 - k), 3.0)
		Sim.FX_FREEZE:
			draw_circle(c, 40.0 * (1.0 - k * 0.5), Color(0.7, 0.9, 1.0, 0.35 * (1.0 - k)))
		Sim.FX_BOOM:
			draw_circle(c, Data.FIREBALL_SPLASH * (0.3 + 0.7 * k), Color(1.0, 0.5, 0.1, 0.5 * (1.0 - k)))
			draw_circle(c, Data.FIREBALL_SPLASH * 0.5 * (1.0 - k), Color(1.0, 0.9, 0.5, 0.8 * (1.0 - k)))
		Sim.FX_WAVE:
			var r := Data.PYRO_RADIUS * (0.2 + 0.8 * k)
			draw_arc(c + Vector2(0, 20), r, 0, TAU, 64, Color(col, 0.8 * (1.0 - k)), 8.0 * (1.0 - k) + 2.0)
		Sim.FX_DRAIN:
			draw_circle(c, 34.0 * (1.0 - k), Color(0.25, 0.05, 0.3, 0.6 * (1.0 - k)))
			draw_arc(c, 10.0 + 30.0 * k, 0, TAU, 24, Color(0.75, 0.4, 0.9, 1.0 - k), 3.0)


# --- Text helpers ---

func _text(pos: Vector2, text: String, size: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	draw_string(_font, pos + Vector2(2, 2), text, align, width, size, Color(0, 0, 0, 0.6 * color.a))
	draw_string(_font, pos, text, align, width, size, color)


## Text on the court: a dark outline so it reads on the light sand.
func _world_text(pos: Vector2, text: String, size: int, color: Color, width: float) -> void:
	draw_string_outline(_font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, width, size, 4, Color(0.08, 0.06, 0.05, 0.85 * color.a))
	draw_string(_font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, width, size, color)


func _mana_symbol(c: Vector2, k: int, r: float, alpha := 1.0) -> void:
	draw_circle(c, r, Color(MANA_COLORS[k], alpha))
	draw_arc(c, r, 0, TAU, 24, Color(0, 0, 0, 0.5 * alpha), 2.0)
	var fs := int(r * 1.2)
	if MANA_LETTERS[k].length() > 1:
		fs = int(r * 0.85)
	draw_string(_font, c + Vector2(-r, fs * 0.36), MANA_LETTERS[k], HORIZONTAL_ALIGNMENT_CENTER, r * 2, fs, Color(MANA_DARK[k], alpha))


func _draw_tex_screen(tex: Texture2D, pos: Vector2, scale: float, mod := Color.WHITE) -> void:
	draw_set_transform(pos, 0.0, Vector2(scale, scale))
	draw_texture(tex, -tex.get_size() * 0.5, mod)
	draw_set_transform(Vector2.ZERO)


# --- HUD ---

## The equipment row under the life panel (between the mana and the enchantment list): only what's
## equipped (weapon, armor, shield), from the outside in. Each box: the item, its bonus, durability
## left as pips, and for Multani's Arm its number in a big badge.
func _draw_equipment(p: Dictionary, i: int, x0: float, left: bool) -> void:
	var y := 100.0
	var used := 0.0  # Width taken so far, from the outer edge.
	var items := []
	for slot in [Data.FX_WEAPON, Data.FX_ARMOR, Data.FX_SHIELD_ITEM]:
		var it: Array = Sim.item_of(p, slot)
		if not it.is_empty():
			items.append(it)  # Nothing in a slot: no box.
	for it in p["ench"]:
		if Data.CARDS[it[0]]["fx"] == Data.FX_ARTIFACT:
			items.append(it)  # Duelyst artifacts, one box each.
	for e in items:
		var cd: Dictionary = Data.CARDS[e[0]]
		var fx: int = cd["fx"]
		var col: Color = MANA_COLORS[cd["c"]]
		var numbered: bool = cd.get("arm", 0) or cd.get("dwarf_arm", 0)
		var w := 176.0 if numbered else 138.0
		var x: float = x0 - 4 + used if left else x0 + 284 - used - w
		used += w + 4
		draw_rect(Rect2(x, y - 11, w, 22), Color(0, 0, 0, 0.7))
		draw_rect(Rect2(x, y - 11, w, 22), Color(col, 0.9), false, 1.5)
		_item_icon(fx, Vector2(x + 10, y), Color.WHITE)
		var label: String = cd["n"]
		var amt: int = int(cd.get("atk", 0)) if fx == Data.FX_ARTIFACT else sim.item_amount(i, fx)
		if amt > 0:
			label += " +%d" % amt
		var right := x + w - 4
		if numbered:
			# Multani's Arm: what it takes off a guarded hit and hits back with, big and green.
			var bx := right - 24
			draw_rect(Rect2(bx, y - 9, 24, 18), Color(0.12, 0.3, 0.1))
			draw_rect(Rect2(bx, y - 9, 24, 18), Color(0.6, 1.0, 0.45), false, 1.5)
			draw_string(_font, Vector2(bx, y + 6), str(sim.shield_number(i)), HORIZONTAL_ALIGNMENT_CENTER, 24, 15, Color(0.8, 1.0, 0.7))
			right = bx - 3
		if cd.has("dur"):
			# Durability left: one pip per point, filled while it's still there.
			for n in int(cd["dur"]):
				var pc := Vector2(right - 4 - (int(cd["dur"]) - 1 - n) * 8, y)  # Left to right, used ones last.
				if n < e[2]:
					draw_circle(pc, 3.2, Color(1.0, 0.85, 0.35))
				else:
					draw_arc(pc, 3.2, 0, TAU, 10, Color(1, 1, 1, 0.35), 1.0)
			right -= int(cd["dur"]) * 8 + 2
		draw_string(_font, Vector2(x + 20, y + 4), label, HORIZONTAL_ALIGNMENT_LEFT, right - x - 20, 10, Color.WHITE)


## A small icon for an equipment slot: a sword, a breastplate or a shield.
func _item_icon(fx: int, c: Vector2, col: Color) -> void:
	match fx:
		Data.FX_WEAPON:
			draw_line(c + Vector2(-5, 5), c + Vector2(5, -5), col, 2.0)
			draw_line(c + Vector2(-5, 1), c + Vector2(-1, 5), col, 2.0)
		Data.FX_ARMOR:
			draw_colored_polygon(PackedVector2Array([c + Vector2(-6, -5), c + Vector2(-2, -6), c + Vector2(0, -4), c + Vector2(2, -6), c + Vector2(6, -5), c + Vector2(4, 6), c + Vector2(-4, 6)]), col)
		_:
			draw_colored_polygon(PackedVector2Array([c + Vector2(-5, -6), c + Vector2(5, -6), c + Vector2(5, 0), c + Vector2(0, 6), c + Vector2(-5, 0)]), col)


## Next to the counters, toward the middle: the graveyard (a skull, how many cards are in it) and the
## Remembrance pile (a pale cairn, how many). When cards go from one to the other a skull flies
## across (presentation only: it watches the pile's size).
func _draw_piles(p: Dictionary, i: int, x0: float, left: bool, f: int) -> void:
	var y := 82.0
	var base := x0 + 288.0 if left else x0 - 116.0
	draw_rect(Rect2(base - 4, y - 10, 112, 20), Color(0, 0, 0, 0.55))
	var sk := Vector2(base + 8, y)
	_skull(sk, Color(0.85, 0.82, 0.75), 1.0)
	draw_string(_font, sk + Vector2(10, 6), str(p.get("graveyard", []).size()), HORIZONTAL_ALIGNMENT_LEFT, 40, 14, Color.WHITE)
	var rc := Vector2(base + 62, y)
	var glow := 0.5 + 0.2 * sin(f * 0.08)
	draw_circle(rc, 8, Color(0.55, 0.75, 1.0, 0.25 * glow))
	draw_colored_polygon(PackedVector2Array([rc + Vector2(-6, 6), rc + Vector2(6, 6), rc + Vector2(4, 0), rc + Vector2(-4, 0)]), Color(0.7, 0.8, 0.95))
	draw_colored_polygon(PackedVector2Array([rc + Vector2(-4, 0), rc + Vector2(4, 0), rc + Vector2(3, -5), rc + Vector2(-3, -5)]), Color(0.8, 0.88, 1.0))
	draw_circle(rc + Vector2(0, -7), 2.5, Color(0.9, 0.95, 1.0))
	draw_string(_font, rc + Vector2(10, 6), str(p.get("remembrance", []).size()), HORIZONTAL_ALIGNMENT_LEFT, 40, 14, Color(0.8, 0.9, 1.0))
	# New cards in the Remembrance pile: a skull flies over from the graveyard for each.
	var n: int = p.get("remembrance", []).size()
	if n > _rem_seen[i]:
		for k in n - _rem_seen[i]:
			_rem_fx.append([i, f + k * 8, sk, rc])
	_rem_seen[i] = n
	for e in _rem_fx:
		if e[0] != i or f < e[1]:
			continue
		var t: float = (f - int(e[1])) / 36.0
		if t > 1.0:
			continue
		var pos: Vector2 = Vector2(e[2]).lerp(e[3], t) - Vector2(0, sin(PI * t) * 26.0)
		_skull(pos, Color(0.85, 0.9, 1.0, 1.0 - t * 0.4), 1.2)
	_rem_fx = _rem_fx.filter(func(e): return f - e[1] <= 36)


## A small skull at c (graveyard icon, the skulls flying to the Remembrance pile).
func _skull(c: Vector2, col: Color, s: float) -> void:
	draw_circle(c + Vector2(0, -2) * s, 6 * s, col)
	draw_rect(Rect2(c + Vector2(-3.5, 2) * s, Vector2(7, 4) * s), col)
	draw_circle(c + Vector2(-2.2, -2) * s, 1.6 * s, Color(0.1, 0.1, 0.12, col.a))
	draw_circle(c + Vector2(2.2, -2) * s, 1.6 * s, Color(0.1, 0.1, 0.12, col.a))


## Under a life panel, on the side away from the crystal note: a tombstone with how many of this
## wizard's creatures have died, and a scroll with how many sorceries and enchantments they've cast.
func _draw_counts(p: Dictionary, x0: float, left: bool) -> void:
	var y := 82.0
	var base := x0 + 280.0 - 112.0 if left else x0 + 12.0
	draw_rect(Rect2(base - 4, y - 10, 104, 20), Color(0, 0, 0, 0.55))
	# Bodies: a rounded tombstone.
	var t := Vector2(base + 8, y)
	draw_rect(Rect2(t + Vector2(-6, -4), Vector2(12, 10)), Color(0.72, 0.72, 0.78))
	draw_circle(t + Vector2(0, -4), 6, Color(0.72, 0.72, 0.78))
	draw_line(t + Vector2(0, -6), t + Vector2(0, 2), Color(0.3, 0.3, 0.35), 1.5)
	draw_line(t + Vector2(-3, -3), t + Vector2(3, -3), Color(0.3, 0.3, 0.35), 1.5)
	draw_string(_font, t + Vector2(10, 6), str(p.get("deaths", 0)), HORIZONTAL_ALIGNMENT_LEFT, 40, 14, Color.WHITE)
	# Spells: a little scroll.
	var sc := Vector2(base + 64, y)
	draw_rect(Rect2(sc + Vector2(-6, -7), Vector2(12, 14)), Color(0.95, 0.88, 0.65))
	draw_circle(sc + Vector2(-6, -7), 2.5, Color(0.8, 0.7, 0.45))
	draw_circle(sc + Vector2(6, 7), 2.5, Color(0.8, 0.7, 0.45))
	for k in 3:
		draw_line(sc + Vector2(-3, -3 + k * 3), sc + Vector2(3, -3 + k * 3), Color(0.5, 0.4, 0.25), 1.0)
	draw_string(_font, sc + Vector2(10, 6), str(p.get("spells", 0)), HORIZONTAL_ALIGNMENT_LEFT, 40, 14, Color.WHITE)

func _draw_hud(s: Dictionary, f: int) -> void:
	var ps: Array = s["players"]
	for i in 2:
		var p: Dictionary = ps[i]
		var left := i == 0
		var x0 := 12.0 if left else W - 12.0 - 280.0
		var col: Color = P_COLORS[i]
		var al := HORIZONTAL_ALIGNMENT_LEFT if left else HORIZONTAL_ALIGNMENT_RIGHT
		draw_rect(Rect2(x0 - 4, 4, 288, 70), Color(0, 0, 0, 0.45))
		var hx := x0 + 32 if left else x0 + 280 - 32
		if not _general_portrait(p["wiz"], Vector2(hx, 66), 0.62, f, not left):
			var head: Texture2D = _head_set(p["wiz"])["hit" if p["hurt"] > 0 else "s"]
			_draw_tex_screen(head, Vector2(hx, 38), 0.52)
		var tx := x0 + 66 if left else x0
		_text(Vector2(tx, 20), "%s  %s" % [_label(i, true), wiz_name(p["wiz"])], 13, col, al, 214)
		# Life.
		var life_col := Color("7dff8a") if p["life"] > 10 else (Color("ffd84a") if p["life"] > 5 else Color("ff4a4a"))
		if p["hurt"] > 0:
			life_col = Color.WHITE
		_text(Vector2(tx, 54), str(p["life"]), 30, life_col, al, 214)
		# Punch damage right now (weapons, artifacts, Overload, timed boosts all counted).
		var punch: int = sim.punch_damage(i)
		_text(Vector2(tx, 70), "ATK %d" % punch, 11, Color("ffb070") if punch > Data.ATTACK_DAMAGE else Color(1, 1, 1, 0.75), al, 214)
		# Mana: one row of pips per colour line, in pick order, in groups of three (a gap and a
		# faint line between groups). Filled = mana, ringed = room up to that line's maximum (the
		# refill timer sweeps the next one), dots = the line's cap. A small arrow marks the line
		# the next crystal feeds.
		var next_k: int = Sim.next_line(p) if p["crystals"] < Sim.crystals_max(p) else -1
		if p["crystal"].size() > 2:
			next_k = int(p["crystal"][2])  # The crystal waiting on the court: the line it feeds.
		var dir := 1.0 if left else -1.0
		# The line guarding drains next (the fullest, as Sim._drain_one_mana picks it).
		var drain_k := -1
		for k in p["mana"].size():
			if p["mana"][k] > 0 and (drain_k < 0 or p["mana"][k] > p["mana"][drain_k]):
				drain_k = k
		var start := tx + 50 if left else tx + 214 - 50
		for k in p["lines"].size():
			var mc: Color = MANA_COLORS[p["lines"][k]]
			var y: float = 33.0 + k * 14.0
			for n in Sim.line_cap(p):
				var pc := Vector2(start + dir * (n * 13.0 + (n / 3) * 6.0), y)
				if n % 3 == 0 and n > 0:
					var gx := pc.x - dir * 9.5
					draw_line(Vector2(gx, y - 6), Vector2(gx, y + 6), Color(1, 1, 1, 0.18), 1.0)
				if n < p["mana"][k]:
					draw_circle(pc, 5.5, mc)
					draw_arc(pc, 5.5, 0, TAU, 12, Color(0, 0, 0, 0.55), 1.0)
					var chg: Array = p.get("charge", [])
					if not chg.is_empty() and n < int(chg[3]) and k == Sim.line_of(p, Data.CARDS[sim.slot_card(i, int(chg[0]), int(chg[1]))]["c"]):
						# A charge spell being held: the mana it will take, ringed in bright yellow.
						draw_arc(pc, 7.5, 0, TAU, 14, Color(1.0, 0.95, 0.35, 0.95), 2.0)
					if k == drain_k and n == p["mana"][k] - 1 and p.get("block_t", 0) > 0 and p["st"] == Sim.ST_BLOCK:
						# Guarding eats into this pip: the dark wedge is how much is already owed. Only
						# while the shield is up (the debt carries over, but a full pip with a wedge
						# looked like mana that never finished filling).
						var owed: float = p["block_t"] / float(Data.BLOCK_DRAIN_FRAMES)
						draw_arc(pc, 2.8, -PI / 2, -PI / 2 + TAU * owed, 10, Color(0, 0, 0, 0.75), 5.5)
				elif n < p["max_mana"][k]:
					draw_arc(pc, 5, 0, TAU, 12, Color(mc, 0.65), 1.5)
					if n == p["mana"][k]:
						draw_arc(pc, 2.5, -PI / 2, -PI / 2 + TAU * p["mana_t"][k] / float(Sim.trickle_frames(p, k)), 8, mc, 2.5)
				else:
					draw_circle(pc, 2, Color(1, 1, 1, 0.12))
			if k == next_k:
				var ax := start - dir * 10.0
				var a := 0.55 + 0.45 * sin(f * 0.15)
				draw_colored_polygon(PackedVector2Array([Vector2(ax + dir * 4, y), Vector2(ax - dir * 2, y - 4), Vector2(ax - dir * 2, y + 4)]), Color(1.0, 0.92, 0.6, a))
		var info := ""
		if p["crystal"].is_empty() and p["crystals"] < Sim.crystals_max(p):
			info = "next crystal in %ds" % ceili(p["crystal_t"] / 60.0)
		elif not p["crystal"].is_empty():
			info = "crystal ready!"
		if not info.is_empty():
			_text(Vector2(x0, 84), info, 10, Color(1.0, 0.92, 0.6, 0.8), al, 280)
		_draw_counts(p, x0, left)
		_draw_piles(p, i, x0, left, f)
		_draw_equipment(p, i, x0, left)
	# Timer.
	_draw_wind(s, f)
	var secs := ceili(maxi(s["time"], 0) / 60.0)
	_text(Vector2(W / 2.0 - 60, 34), "%d:%02d" % [secs / 60, secs % 60], 22, Color.WHITE if secs > 30 else Color("ff5a5a"), HORIZONTAL_ALIGNMENT_CENTER, 120)
	# Spell menus (yours; both in local 2P) and enchantments in play.
	for i in 2:
		var mine := (local_player < 0 or local_player == i) and i != cpu_player
		if mine:
			_draw_menu(ps[i], i, s)
		_draw_enchantments(ps[i], i, mine)
	if not status_text.is_empty():
		_text(Vector2(0, H - 4), status_text, 10, Color(1, 1, 1, 0.45), HORIZONTAL_ALIGNMENT_CENTER, W)


const BOX_W := 132.0
const BOX_H := 30.0
## Diamond spots for slot buttons X (left), A (bottom), B (right), and Y (top).
const DIAMOND := [Vector2(-138, 0), Vector2(0, 33), Vector2(138, 0)]
const DIAMOND_Y := Vector2(0, -31)
## Xbox face-button colours: X, A, B, Y.
const BTN_COLORS := [Color("3d7fe0"), Color("3fbf4f"), Color("e0413d"), Color("e8c23a")]
const BTN_NAMES := ["X", "A", "B", "Y"]
const P1_KEYS := ["J", "K", "L", "I"]
const P2_KEYS := ["4", "5", "6", "8"]
const KIND_COLORS := [Color("d07ad6"), Color("e0b060"), Color("6fc6d8")]
## The Winds of Fate page's colour (Y on the spell menu).
const WINDS_COLOR := Color("b9e3d6")


## The Winds of Fate under the timer: a compass needle pointing the way the wind blows (north up)
## and its name, flashing when it turns.
func _draw_wind(s: Dictionary, f: int) -> void:
	if s["winds"].is_empty():
		return
	var c := Vector2(W / 2.0 - 34, 60)
	var since: int = f - int(s["wind_at"])
	var flash := clampf(1.0 - since / 60.0, 0.0, 1.0)
	draw_circle(c, 11, Color(0.06, 0.05, 0.08, 0.85))
	draw_arc(c, 11, 0, TAU, 24, Color(WINDS_COLOR, 0.6 + 0.4 * flash), 1.5 + 2.0 * flash)
	var a: float = -PI / 2 + s["wind"] * PI / 8  # 16 directions, north up.
	var d := Vector2.from_angle(a)
	var side := Vector2(-d.y, d.x)
	draw_colored_polygon(PackedVector2Array([c + d * 9, c + side * 4 - d * 3, c - side * 4 - d * 3]), WINDS_COLOR)
	draw_line(c - d * 3, c - d * 8, Color(WINDS_COLOR, 0.6), 2.0)
	var col := WINDS_COLOR.lerp(Color.WHITE, flash)
	draw_string(_font, c + Vector2(16, 5), "%s WIND" % Data.WIND_NAMES[s["wind"]], HORIZONTAL_ALIGNMENT_LEFT, 240, 12 + int(4 * flash), col)


## The spell menu as a face-button diamond under the court. Top level: the three card types;
## inside one: a page of its cards on X / A / B, BACK on Y, and LT / RT for the other page.
func _draw_menu(p: Dictionary, i: int, s: Dictionary) -> void:
	var c := Vector2(212.0 if i == 0 else W - 212.0, H - 50.0)
	if touch_menu:
		c = TOUCH_MENU_CENTRE
	var keys: Array = P2_KEYS if (i == 1 and local_player < 0) else P1_KEYS
	var menu: int = p["menu"]
	var fight: bool = s["phase"] == Sim.PH_FIGHT
	if menu == Sim.MENU_TOP:
		for k in Data.SLOTS:
			var q: Array = p["book"][k]
			var r := Rect2(c + DIAMOND[k] - Vector2(BOX_W, BOX_H) * 0.5, Vector2(BOX_W, BOX_H))
			var a := 1.0 if not q.is_empty() else 0.35
			draw_rect(r, Color(0.06, 0.05, 0.08, 0.9 * a))
			draw_rect(r, Color(KIND_COLORS[k], a), false, 2.0)
			draw_string(_font, r.position + Vector2(22, 13), Data.KIND_NAMES[k], HORIZONTAL_ALIGNMENT_LEFT, BOX_W - 24, 11, Color(KIND_COLORS[k], a))
			var ready := 0
			for n in q.size():
				ready += int(sim.can_cast(i, k, n))
			var sub := "%d card%s" % [q.size(), "" if q.size() == 1 else "s"]
			if ready > 0 and fight:
				sub += " · %d ready" % ready
			draw_string(_font, r.position + Vector2(22, 26), sub, HORIZONTAL_ALIGNMENT_LEFT, BOX_W - 24, 9, Color(1, 1, 1, 0.6 * a))
			_button_badge(r, k, keys[k], a)
		# Y: the Winds of Fate (the colourless cards both wizards were dealt).
		var ry := Rect2(c + DIAMOND_Y - Vector2(BOX_W, 24) * 0.5, Vector2(BOX_W, 24))
		var wa := 1.0 if not p["winds"].is_empty() else 0.35
		draw_rect(ry, Color(0.06, 0.05, 0.08, 0.9 * wa))
		draw_rect(ry, Color(WINDS_COLOR, wa), false, 2.0)
		draw_string(_font, ry.position + Vector2(22, 16), "WINDS OF FATE", HORIZONTAL_ALIGNMENT_LEFT, BOX_W - 24, 9, Color(WINDS_COLOR, wa))
		_button_badge(ry, 3, keys[3], wa)
		return
	var page: int = p["page"]
	for k in Data.SLOTS:
		var r := Rect2(c + DIAMOND[k] - Vector2(BOX_W, BOX_H) * 0.5, Vector2(BOX_W, BOX_H))
		var slot := page * Data.SLOTS + k
		var id := sim.slot_card(i, menu, slot)
		if id < 0:
			draw_rect(r, Color(0, 0, 0, 0.3))
			draw_rect(r, Color(1, 1, 1, 0.12), false, 1.0)
			continue
		var enabled_n: int = Sim.enabled_count(p, Sim.book_card(p, menu, slot))
		# A multi-spell shows only the form it would come out as right now (it changes as mana grows).
		var is_form: bool = Data.CARDS[id].has("forms")
		id = sim.shown_form(i, id)
		var cd: Dictionary = Data.CARDS[id]
		var ok: bool = fight and sim.can_cast(i, menu, slot)
		var line := Sim.pay_line(p, cd)
		var have: int = Sim.hybrid_mana(p, cd)
		if cd["c"] == Data.COLORLESS:
			have = sim.total_mana(p)  # Paid from any mana.
		var a := 1.0 if ok else 0.55
		draw_rect(r, Color(BLOODBOUND_DARK if cd.get("bloodbound", false) else MANA_DARK[cd["c"]], 0.95))
		draw_rect(r.grow(-2), Color(card_color(id).darkened(0.55), a))
		draw_rect(r, Color(card_color(id), a), false, 2.0)
		# Cost, in its colour of mana (gold for a gold card).
		draw_circle(r.position + Vector2(BOX_W - 9, 9), 7, Color(card_color(id), a))
		draw_arc(r.position + Vector2(BOX_W - 9, 9), 7, 0, TAU, 12, Color(0, 0, 0, 0.6), 1.0)
		var cost: int = sim.cost_of(i, id)
		draw_string(_font, r.position + Vector2(BOX_W - 18, 13), str(cost), HORIZONTAL_ALIGNMENT_CENTER, 18, 11, MANA_DARK[cd["c"]] if cost == cd["cost"] else (Color("b01010") if cost > cd["cost"] else Color("0a6a14")))
		draw_string(_font, r.position + Vector2(22, 13), cd["n"], HORIZONTAL_ALIGNMENT_LEFT, BOX_W - 40, 10, Color(1, 1, 1, a))
		if enabled_n > 0:
			# Enabled: a glowing frame and a badge ("+1/+1", times how many are waiting).
			draw_rect(r.grow(2), Color(ENABLED_COLOR, 0.6 + 0.3 * sin(sim.s["frame"] * 0.15)), false, 2.5)
			var badge := "+1/+1" + (" x%d" % enabled_n if enabled_n > 1 else "")
			var bw := 44.0 if enabled_n > 1 else 32.0
			draw_rect(Rect2(r.position + Vector2(BOX_W - bw - 20, -9), Vector2(bw, 12)), Color(0.05, 0.25, 0.08, 0.95))
			draw_string(_font, r.position + Vector2(BOX_W - bw - 20, 0), badge, HORIZONTAL_ALIGNMENT_CENTER, bw, 9, ENABLED_COLOR)
		var info: String = cd["txt"]
		if cd["k"] == Data.CREATURE:
			var role := Data.role_of(id)
			var st: Array = sim.summon_stats(i, id, true)  # What it would come out as now (Kings, Avatars).
			var bonus: int = sim.elf_bonus(i, id)
			info = "%d/%d%s%s" % [st[0] + bonus, st[1] + bonus, " fly" if cd["fly"] else "", "" if role == Data.ATTACKER else " · " + Data.ROLE_NAMES[role]]
			if cd.has("pay"):
				info = Data.cost_text(id) + " · " + info  # Gold: what each colour pays.
			if cd.has("up_cost"):
				info += " · %d: %d/%d" % [cd["up_cost"], cd["up_p"], cd["up_t"]]
			if cd.has("regen_pay"):
				var parts := []
				for pc in cd["regen_pay"]:
					parts.append("%d%s" % [pc[1], "WUBRG"[pc[0]] if pc[0] < 5 else "C"])
				info += " · regen " + " ".join(parts)  # A gold regenerate (Trestle Troll).
			elif cd.get("regen", 0) > 0:
				info += " · regen %d" % cd["regen"]
		elif sim.wild_maxed(i, id):
			info = "Overgrown: all your green → a random Fate creature"
		elif cd.get("hidden", false) and not is_form:
			info = "Legend's gift: " + info
		if cd.get("winds", false) and Data.SEASON_AVATARS[p.get("season", 0)] != "":
			# A season's second cast.
			var av := Data.card_id_any(Data.SEASON_AVATARS[p["season"]])
			if av >= 0:
				info = "%d: %s · %s" % [Data.CARDS[av]["cost"], Data.CARDS[av]["n"], info]
		draw_string(_font, r.position + Vector2(22, 25), info, HORIZONTAL_ALIGNMENT_LEFT, BOX_W - 26, 8, Color(1.0, 0.92, 0.6, 0.85 * a))
		if have < cost:
			# How far its colour's mana is from paying for it.
			var frac: float = float(have) / cost
			draw_rect(Rect2(r.position + Vector2(0, BOX_H - 3), Vector2(BOX_W * frac, 3)), Color(MANA_COLORS[cd["c"]], 0.8))
		_button_badge(r, k, keys[k], a)
	# Y: back up a level (and which page this is).
	var ry := Rect2(c + DIAMOND_Y - Vector2(BOX_W, 24) * 0.5, Vector2(BOX_W, 24))
	draw_rect(ry, Color(0.06, 0.05, 0.08, 0.9))
	draw_rect(ry, Color(WINDS_COLOR if menu == Sim.MENU_WINDS else KIND_COLORS[menu], 0.8), false, 2.0)
	var pages := Sim.pages_of(p, menu)
	var label := "BACK" + ("  · page %d/%d" % [page + 1, pages] if pages > 1 else "")
	if menu == Sim.MENU_WINDS:
		label = "BACK · %s wind" % Data.WIND_SHORT[s["wind"]]
	draw_string(_font, ry.position + Vector2(22, 16), label, HORIZONTAL_ALIGNMENT_LEFT, BOX_W - 24, 10, Color(1, 1, 1, 0.85))
	_button_badge(ry, 3, keys[3], 1.0)
	if pages > 1:
		var pk: Array = ["1", "3"] if (i == 1 and local_player < 0) else ["Q", "E"]
		_text(c + DIAMOND_Y + Vector2(-BOX_W / 2 - 64, 5), "< LT %s" % pk[0], 10, Color(1, 1, 1, 0.6), HORIZONTAL_ALIGNMENT_RIGHT, 60)
		_text(c + DIAMOND_Y + Vector2(BOX_W / 2 + 4, 5), "%s RT >" % pk[1], 10, Color(1, 1, 1, 0.6), HORIZONTAL_ALIGNMENT_LEFT, 60)


## A round face-button badge on the left of a box (pad letter), with the keyboard key under it.
func _button_badge(r: Rect2, k: int, key: String, a: float) -> void:
	var pos := r.position + Vector2(10, minf(11, r.size.y / 2 - 2))
	draw_circle(pos, 7.5, Color(BTN_COLORS[k], a))
	draw_string(_font, pos + Vector2(-9, 4), BTN_NAMES[k], HORIZONTAL_ALIGNMENT_CENTER, 18, 10, Color(1, 1, 1, a))
	if r.size.y >= 28:
		draw_string(_font, pos + Vector2(-9, 17), key, HORIZONTAL_ALIGNMENT_CENTER, 18, 8, Color(1, 1, 1, 0.55 * a))


## Enchantments in play (they stay until dispelled), down the outer edge of the screen.
func _draw_enchantments(p: Dictionary, i: int, _mine: bool) -> void:
	var y := 130.0
	for e in p["ench"]:
		if Data.is_equipment(e[0]):
			continue  # Shown in the equipment row under the life panel.
		var cd: Dictionary = Data.CARDS[e[0]]
		var x := 2.0 if i == 0 else W - 2.0 - 150.0
		draw_rect(Rect2(x, y - 12, 150, 16), Color(MANA_DARK[cd["c"]], 0.85))
		draw_rect(Rect2(x, y - 12, 4, 16), MANA_COLORS[cd["c"]])
		var label: String = ("[Equip] " if Data.is_equipment(e[0]) else "") + cd["n"]
		if cd["fx"] == Data.FX_THOUGHTSEIZE and e[2] >= 0:
			label += ": " + Data.CARDS[e[2]]["n"]  # The enemy's card it locks.
		if cd.has("dur") and Data.is_equipment(e[0]):
			label += " (%d)" % e[2]  # Durability left.
		_text(Vector2(x + 8, y), label, 10, Color.WHITE, HORIZONTAL_ALIGNMENT_LEFT, 140)
		y += 18.0


func _draw_banner(id: int, age: int) -> void:
	if age > 80 or age < 0:
		return
	var a := clampf(1.0 - (age - 50) / 30.0, 0.0, 1.0)
	var size := 64 if id != Sim.BANNER_FIGHT else 80
	var col := Color("ffe27a", a) if id != Sim.BANNER_KO else Color("ff5a5a", a)
	_text(Vector2(0, H / 2.0 + 10), BANNERS[id], size, col, HORIZONTAL_ALIGNMENT_CENTER, W)


func _draw_result(s: Dictionary) -> void:
	if s["phase_t"] < 50:
		return
	draw_rect(Rect2(0, H / 2.0 - 80, W, 150), Color(0, 0, 0, 0.6))
	var w: int = s["winner"]
	var text := "DRAW"
	if w >= 0:
		text = _label(w, true) + (" WIN!" if w == local_player else " WINS")
	_text(Vector2(0, H / 2.0), text, 56, P_COLORS[w] if w >= 0 else Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, W)
	if s["phase_t"] >= Sim.RESULT_WAIT:
		_text(Vector2(0, H / 2.0 + 44), "A or X: back to colour select", 16, Color(1, 1, 1, 0.8), HORIZONTAL_ALIGNMENT_CENTER, W)


# --- Colour select ---

## The play mode screen: the three modes side by side, the chosen one lit up.
func _draw_modes(s: Dictionary) -> void:
	var f: int = s["frame"]
	_text(Vector2(0, 62), "BATTLEGROUNDS", 44, Color("f3ead0"), HORIZONTAL_ALIGNMENT_CENTER, W)
	_text(Vector2(0, 90), "Online: playing P1's mode", 16, Color(0.8, 0.75, 0.65), HORIZONTAL_ALIGNMENT_CENTER, W)
	var n: int = Data.MODES.size()
	var gap := 16.0
	var bw: float = (W - 40.0 - (n - 1) * gap) / n
	var x0 := (W - n * bw - (n - 1) * gap) / 2.0
	for k in n:
		var r := Rect2(x0 + k * (bw + gap), 120, bw, 310)
		var on: bool = s["mode"] == k
		var col: Color = MANA_COLORS[[Data.RED, Data.BLUE, Data.WHITE, Data.GREEN][k]]
		draw_rect(r, Color(0, 0, 0, 0.5 if on else 0.3))
		draw_rect(r, Color(col, 1.0 if on else 0.35), false, 4.0 if on else 2.0)
		if on:
			draw_rect(r.grow(6 + 2 * sin(f * 0.1)), Color(col, 0.25), false, 2.0)
		# A ring of mana circles: one colour for the original, more for the newer modes.
		var c := r.position + Vector2(bw / 2.0, 115)
		for m in 5:
			var a := f * 0.004 + m * TAU / 5
			draw_circle(c + Vector2.from_angle(a) * 46, 12 + (4 if on else 0), Color(MANA_COLORS[m], (0.5 if on else 0.25) if m <= k + 1 else 0.08))
		draw_circle(c, 26, Color(col, 0.35 if on else 0.15))
		_text(Vector2(r.position.x, r.position.y + 225), str(Data.MODES[k][0]), 14, Color.WHITE if on else Color(1, 1, 1, 0.6), HORIZONTAL_ALIGNMENT_CENTER, bw)
		_text(Vector2(r.position.x, r.position.y + 255), str(Data.MODES[k][1]), 12, Color(0.85, 0.8, 0.7, 1.0 if on else 0.5), HORIZONTAL_ALIGNMENT_CENTER, bw)
	_text(Vector2(0, 475), "P1's mode...", 15, Color(1, 1, 1, 0.75), HORIZONTAL_ALIGNMENT_CENTER, W)


func _draw_select(s: Dictionary) -> void:
	var f: int = s["frame"]
	# Backdrop: the summoning circle, slowly turning.
	var mid := Vector2(W / 2.0, H / 2.0 + 20)
	for k in 5:
		var a := f * 0.003 - PI / 2 + k * TAU / 5
		draw_circle(mid + Vector2.from_angle(a) * 150, 46, Color(MANA_COLORS[k], 0.06))
	draw_arc(mid, 150, 0, TAU, 64, Color(1, 1, 1, 0.05), 3.0)
	_text(Vector2(0, 52), "BATTLEGROUNDS", 44, Color("f3ead0"), HORIZONTAL_ALIGNMENT_CENTER, W)
	var picking_cpu: bool = cpu_player >= 0 and s["sel"][1 - cpu_player]["ready"] and not s["sel"][cpu_player]["ready"]
	var sub := "Now choose your opponent: the CPU's wizard (and colours)" if picking_cpu else ("Choose your faction's general" if s["mode"] == Data.MODE_DUELYST else "Choose up to %d colours and your wizard" % Data.max_colors(s["mode"]))
	_text(Vector2(0, 76), sub, 15, Color(0.8, 0.75, 0.65), HORIZONTAL_ALIGNMENT_CENTER, W)
	_text(Vector2(0, 94), str(Data.MODES[s["mode"]][0]).capitalize(), 12, Color(0.75, 0.7, 0.6, 0.8), HORIZONTAL_ALIGNMENT_CENTER, W)
	# Timed casting tick box (Y toggles it; Traditional is always timed).
	var timed: bool = s.get("timed_cast", false) or s["mode"] == Data.MODE_TRADITIONAL
	var bx := Vector2(W / 2.0 - 120, 500)
	draw_rect(Rect2(bx, Vector2(16, 16)), Color(0, 0, 0, 0.5))
	draw_rect(Rect2(bx, Vector2(16, 16)), Color("f3ead0"), false, 2.0)
	if timed:
		draw_line(bx + Vector2(3, 8), bx + Vector2(7, 13), Color("7dff8a"), 3.0)
		draw_line(bx + Vector2(7, 13), bx + Vector2(14, 2), Color("7dff8a"), 3.0)
	_text(bx + Vector2(24, 13), "Timed casting: 0.5 s per mana  (Y)", 13, Color("f3ead0"), HORIZONTAL_ALIGNMENT_LEFT, 300)
	if Data.nth_selectable(0, s["mode"]) < 0 or not Data.selectable(Data.nth_selectable(0, s["mode"]), s["mode"]):
		_text(Vector2(0, H / 2.0), "No characters for this mode yet: build one in Spell Books (set its Mode).", 16, Color("ff9a7a"), HORIZONTAL_ALIGNMENT_CENTER, W)
	for i in 2:
		var sel: Dictionary = s["sel"][i]
		var col: Color = P_COLORS[i]
		var cx := W * 0.25 if i == 0 else W * 0.75
		var panel := Rect2(cx - 220, 96, 440, 390)
		draw_rect(panel, Color(0, 0, 0, 0.35))
		draw_rect(panel, Color(col, 0.6 if not sel["ready"] else 1.0), false, 2.0 if not sel["ready"] else 4.0)
		_text(Vector2(panel.position.x, 120), _label(i, true), 18, col, HORIZONTAL_ALIGNMENT_CENTER, panel.size.x)
		# Wizard.
		var wz: int = sel["wiz"]
		if not _general_portrait(wz, Vector2(cx, 226), 1.25, f, i == 1):
			var head: Texture2D = _head_set(wz)["roar" if sel["ready"] else "s"]
			_draw_tex_screen(head, Vector2(cx, 180), 0.85)
		_text(Vector2(panel.position.x, 238), "< %s >" % wiz_name(wz) if not sel["ready"] else wiz_name(wz), 15, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, panel.size.x)
		# Colours (Magic's five, or the six Duelyst factions).
		var mode_cols: Array = Data.mode_colors(s["mode"])
		var step: float = 320.0 / maxf(mode_cols.size() - 1, 1)
		for idx in mode_cols.size():
			var k: int = mode_cols[idx]
			var c := Vector2(cx - 160 + idx * step, 290)
			var on: bool = (sel["colors"] >> k) & 1
			if on:
				draw_circle(c, 32, Color(MANA_COLORS[k], 0.25 + 0.1 * sin(f * 0.1 + k)))
			_mana_symbol(c, k, 24, 1.0 if on else 0.35)
			var active: bool = i != cpu_player or (picking_cpu and not cpu_auto)
			if sel["cur"] == idx and not sel["ready"] and active:
				draw_arc(c, 31, 0, TAU, 32, col, 3.0)
			# Pick order: the order crystals feed the mana lines.
			var order: int = sel["order"].find(k)
			if order >= 0:
				draw_circle(c + Vector2(20, -20), 9, Color(0.05, 0.04, 0.06))
				draw_string(_font, c + Vector2(11, -16), str(order + 1), HORIZONTAL_ALIGNMENT_CENTER, 18, 12, Color.WHITE)
			_text(Vector2(c.x - 40, 334), Data.COLOR_NAMES[k], 10, Color(MANA_COLORS[k], 1.0 if on else 0.45), HORIZONTAL_ALIGNMENT_CENTER, 80)
		# The 12-card spell book this makes, by type (a Workshop book if this wizard has one).
		var book := Data.book_for(wz, sel["order"])
		if not Data.precon(wz).is_empty():
			var built: bool = Data.precon(wz).get("built", false)
			_text(Vector2(panel.position.x, 258), "Your spell book · colours set" if built else "Pre-constructed deck · colours set", 11, Color("ffe9a8"), HORIZONTAL_ALIGNMENT_CENTER, panel.size.x)
		elif Data.BOOKS.has(wz):
			_text(Vector2(panel.position.x, 258), "Workshop spell book · colours set", 11, Color("ffe9a8"), HORIZONTAL_ALIGNMENT_CENTER, panel.size.x)
		for kind in 3:
			var names := []
			for id in book[kind]:
				names.append(Data.CARDS[id]["n"])
			if names.is_empty():
				continue
			var y := 358.0 + kind * 30.0
			_text(Vector2(panel.position.x + 10, y), "%s (%d)" % [Data.KIND_NAMES[kind], names.size()], 10, KIND_COLORS[kind], HORIZONTAL_ALIGNMENT_LEFT, 120)
			var text := " · ".join(names)
			draw_string(_font, Vector2(panel.position.x + 10, y + 13), text, HORIZONTAL_ALIGNMENT_LEFT, panel.size.x - 20, 9, Color(1, 1, 1, 0.65))
		var state := ""
		if sel["ready"]:
			state = "READY!"
		elif i == cpu_player and cpu_auto:
			state = "CPU choosing its colours..."
		elif i == cpu_player and not picking_cpu:
			state = "you pick this one next"
		elif i == cpu_player:
			state = "X ready (no colours = CPU picks) · Y back"
		elif sel["colors"] == 0:
			state = "pick at least one colour"
		else:
			state = "%d / %d colours · X to ready" % [Data.color_count(sel["colors"]), Data.max_colors(s["mode"])]
		# Every character has a season (chosen in Spell Books) and it stays hidden.
		_text(Vector2(panel.position.x, 450), "Season: chosen in spell book (hidden)", 12, Color("ffd36a"), HORIZONTAL_ALIGNMENT_CENTER, panel.size.x)
		_text(Vector2(panel.position.x, 470), state, 14, Color(1, 1, 1, 0.95 if sel["ready"] else 0.7), HORIZONTAL_ALIGNMENT_CENTER, panel.size.x)
	_text(Vector2(0, H - 30), "Pad: stick colour · A pick · up/down wizard · X ready      Keys P1: A/D · K pick · W/S · J ready      P2: arrows · Num5 · Num4", 12, Color(1, 1, 1, 0.55), HORIZONTAL_ALIGNMENT_CENTER, W)
	_text(Vector2(0, H - 14), "Duel: LB attack · RB guard · L3 dodge · X sorcery · A creature · B enchantment · Y back · LT/RT page   (keys: U O Space · J K L I · Q E)", 12, Color(1, 1, 1, 0.45), HORIZONTAL_ALIGNMENT_CENTER, W)
	if not status_text.is_empty():
		_text(Vector2(0, H - 1), status_text, 10, Color(1, 1, 1, 0.35), HORIZONTAL_ALIGNMENT_CENTER, W)
