class_name Sim
extends RefCounted
## The whole game: every bit of state lives in the dictionary `s`, and tick() advances it exactly
## one frame from that frame's inputs. Nothing else changes gameplay.
##
## A duel in the spirit of Magic: The Gathering Battlegrounds, seen from overhead (docs/DESIGN.md):
##   - select screen (part of the Sim, so it works the same online): each player picks a wizard
##     and one to three of the five colours, then readies up;
##   - the arena is a court: each wizard owns a half, and standing on the enemy's half hurts;
##   - two wizards, 20 life each; they walk, melee, block, dodge and cast from a 12-card spell
##     book: pick a category (sorcery / creature / enchantment), then one of its cards (three to a
##     page, the triggers flip pages);
##   - each colour is its own line of mana and cards cost mana of their colour. Large mana crystals
##     on each wizard's half grow the lines one at a time, in the order the colours were picked
##     (each crystal comes 3 s later than the last); lines refill slowly up to their maximum;
##   - enchantments stay in play until dispelled (Disenchant, Tranquility);
##   - a summoned creature leaves a portal where it was summoned. Attackers walk at the enemy
##     wizard, fighting enemy creatures they meet on the way; after every fight they dematerialize
##     and form again at their portal. Defenders hold their summoning spot. Backliners' portals
##     are at the back wall; they walk back there and work from it. Every role respawns at its
##     portal after a fight, keeping its damage. Ground creatures can't reach flyers.
##
## Built for delay-based rollback (RollbackSession): integers only (FMath), save_state() /
## load_state() copy `s`, no engine physics or nodes. The View only reads `s`.

const ONE := FMath.ONE
const TRIG := FMath.TRIG

## PH_MODE: the play mode screen (Data.MODES) before the character select; the game starts there
## (start_at_mode), tests start straight at PH_SELECT.
enum { PH_SELECT, PH_INTRO, PH_FIGHT, PH_RESULT, PH_MODE }
enum { ST_IDLE, ST_WALK, ST_ATTACK, ST_BLOCK, ST_DODGE, ST_STUN, ST_DEAD }
## Creature states. FORM: appearing at the portal (first summon or after a fight);
## VANISH: dematerializing after a fight (can't be hit or targeted); ATTACK: one blow at a wizard
## (or a ranged shot); FIGHT: locked in rounds of combat with another creature ("foe").
enum { CR_FORM, CR_MOVE, CR_ATTACK, CR_VANISH, CR_DEAD, CR_FIGHT }
enum { SHOT_BOLT, SHOT_FIREBALL, SHOT_PING, SHOT_MISSILE }
enum { FX_HIT, FX_BLOCK, FX_CAST, FX_SUMMON, FX_DEATH, FX_ORB, FX_HEAL, FX_FREEZE, FX_BOOM, FX_WAVE, FX_DRAIN, FX_MANA, FX_BURN, FX_VANISH, FX_DUELYST }
enum { BANNER_READY, BANNER_FIGHT, BANNER_KO, BANNER_TIME }

const FX_LIFE := 36
## A Duelyst spell's animation (FX_DUELYST, its colour slot is the card id) plays longer.
const FX_LONG_LIFE := 120
const INTRO_FRAMES := 100
const GO_AT := 70
const RESULT_WAIT := 120
const CREATURE_R := [18, 26, 34]
## Creatures a wizard can have out at once; tokens (Living Hive's Insects, Dwarvish Dragoon's Cavalry) don't count.
const MAX_CREATURES := 7
const SOUTH_PLUS_CREATURES := 5
const SOUTH_PLUS_COPIES := 2
const CORPSE_FRAMES := 40
## Spell menu level: the category list, else the open category (Data.SORCERY etc.).
const MENU_TOP := -1
## The Winds of Fate page (Y on the top menu): p["winds"], one sorcery / creature / enchantment.
const MENU_WINDS := 3

var s := {}
## frame -> PackedInt32Array([p1_input, p2_input]). Filled by whoever drives the Sim.
var input_history := {}
var world_frame: int:
	get:
		return s["frame"]


func _init() -> void:
	s = {
		"frame": 0,
		"phase": PH_SELECT,
		# The play mode (Data.MODES), picked on the title menu (Modern until then: the tests).
		"mode": Data.MODE_NEW,
		"phase_t": 0,
		"prev": [0, 0],
		"sel": [_new_sel(0), _new_sel(1)],
		# Timed casting (the select screen's tick box, Y): every spell takes half a second per mana
		# spent instead of 1 s (Traditional always does).
		"timed_cast": true,
		"winner": -1,
		"time": Data.MATCH_FRAMES,
		"players": [],
		"cr": [],
		"shots": [],
		"shards": [],
		"strikes": [],
		"winds": [], "wind": 0, "wind_t": 0, "wind_at": 0, "wind_cards": [],
		"fx": [],
		"banner": [],
		"next_id": 1,
		"duels": 0,
	}


static func _new_sel(i: int) -> Dictionary:
	# Start each player on a character with a spell book (the first two in the list).
	var sel := {"cur": 0 if i == 0 else 4, "colors": 0, "order": [], "wiz": Data.nth_selectable(i, Data.MODE_NEW), "ready": false, "season": 0}
	_apply_book(sel)
	return sel


## A character with a fixed book (a precon, or a Workshop book) plays its colours: they're set
## (and locked) on select.
static func _apply_book(sel: Dictionary) -> void:
	var fixed := Data.fixed_book(sel["wiz"])
	# The season comes with the character (built in Spell Books), never picked on this screen.
	sel["season"] = fixed.get("season", 0)
	if not fixed.is_empty():
		sel["order"] = fixed["order"].duplicate()
		sel["colors"] = 0
		for c in sel["order"]:
			sel["colors"] |= 1 << c


func save_state() -> Dictionary:
	return s.duplicate(true)


func load_state(d: Dictionary) -> void:
	s = d.duplicate(true)


# --- Frame ---

func tick() -> void:
	var inputs: PackedInt32Array = input_history.get(s["frame"], PackedInt32Array([0, 0]))
	var prev: Array = s["prev"]
	match s["phase"]:
		PH_MODE:
			_tick_mode(inputs, prev)
		PH_SELECT:
			_tick_select(inputs, prev)
		PH_INTRO:
			if s["phase_t"] == GO_AT:
				s["banner"] = [BANNER_FIGHT, s["frame"]]
			if s["phase_t"] >= INTRO_FRAMES:
				_set_phase(PH_FIGHT)
			_tick_world(PackedInt32Array([0, 0]), [0, 0])
		PH_FIGHT:
			_tick_world(inputs, prev)
			s["time"] -= 1
			_check_end()
		PH_RESULT:
			_tick_world(PackedInt32Array([0, 0]), [0, 0])
			if s["phase_t"] >= RESULT_WAIT:
				for i in 2:
					if InputBits.just_pressed(inputs[i], prev[i], InputBits.BTN_A) or InputBits.just_pressed(inputs[i], prev[i], InputBits.BTN_X):
						for sel in s["sel"]:
							sel["ready"] = false
						_set_phase(PH_SELECT)
						break
	var fx: Array = s["fx"]
	while not fx.is_empty() and s["frame"] - fx[0][2] > (FX_LONG_LIFE if fx[0][3] == FX_DUELYST else FX_LIFE):
		fx.pop_front()
	s["prev"] = [inputs[0], inputs[1]]
	s["phase_t"] += 1
	s["frame"] += 1


func _set_phase(ph: int) -> void:
	s["phase"] = ph
	s["phase_t"] = -1  # tick() adds 1 at the end of this frame.


# --- Select screen ---

## Left / right: colour cursor; A: pick or drop that colour; up / down: wizard; X: ready.
## The most life a wizard can heal up to: 20 (Data.MAX_LIFE), or no limit in Traditional
## Battlegrounds (where Test of Endurance's 50 can be reached with life alone).
## Wizard w gains n life, up to life_cap(). Plus South+ (the user's rule, 2026-11-27): whatever
## would go past it refills w's white mana instead (up to its maximum); with no white, it's lost.
## `overflow`: the colours the extra goes to, in order (white alone unless a card says otherwise:
## High King of Prosperity's lifelink fills green first, then white).
func _gain_life(w: Dictionary, n: int, overflow := [Data.WHITE]) -> void:
	var over: int = w["life"] + n - life_cap()
	w["life"] = mini(w["life"] + n, life_cap())
	if over > 0 and s["mode"] == Data.MODE_SOUTH_PLUS:
		for col in overflow:
			var k := line_of(w, col)
			if over > 0 and k >= 0 and w["mana"][k] < w["max_mana"][k]:
				var add: int = mini(over, w["max_mana"][k] - w["mana"][k])
				w["mana"][k] += add
				over -= add
				_fx(w["x"], w["y"], FX_MANA, col)


func life_cap() -> int:
	if s["mode"] == Data.MODE_DUELYST:
		return Data.DUELYST_LIFE  # Generals start at 25 and heal back up to it.
	return 1 << 30 if s["mode"] == Data.MODE_TRADITIONAL else Data.MAX_LIFE


## Opens the game on the play mode screen (the game calls it at the start; both machines online).
func start_at_mode() -> void:
	s["phase"] = PH_MODE
	s["phase_t"] = 0
	s["mode"] = Data.MODE_TRADITIONAL  # The cursor starts on the left.


## Plays in mode m (the title menu's pick, offline): each player starts on one of its characters.
func set_mode(m: int) -> void:
	s["mode"] = m
	for k in 2:
		var sel: Dictionary = s["sel"][k]
		sel["ready"] = false
		if not Data.selectable(sel["wiz"], m):
			sel["wiz"] = Data.nth_selectable(k, m)
			if not Data.selectable(sel["wiz"], m):
				sel["wiz"] = Data.nth_selectable(0, m)
			_apply_book(sel)


## The play mode screen (online only: P1's game steps it to the mode picked on its title menu):
## left / right and X (or A); then it's the character select.
func _tick_mode(inputs: PackedInt32Array, prev: Array) -> void:
	var inp := inputs[0]
	var pr: int = prev[0]
	var n: int = Data.MODES.size()
	if InputBits.just_pressed(inp, pr, InputBits.LEFT):
		s["mode"] = (s["mode"] + n - 1) % n
	if InputBits.just_pressed(inp, pr, InputBits.RIGHT):
		s["mode"] = (s["mode"] + 1) % n
	if InputBits.just_pressed(inp, pr, InputBits.BTN_X) or InputBits.just_pressed(inp, pr, InputBits.BTN_A):
		set_mode(s["mode"])
		_set_phase(PH_SELECT)


func _tick_select(inputs: PackedInt32Array, prev: Array) -> void:
	for i in 2:
		var sel: Dictionary = s["sel"][i]
		var inp := inputs[i]
		var pr: int = prev[i]
		if InputBits.just_pressed(inp, pr, InputBits.BTN_Y) and not sel["ready"]:
			s["timed_cast"] = not s.get("timed_cast", false)  # The tick box (either player).
		if InputBits.just_pressed(inp, pr, InputBits.BTN_X):
			# Only one of this mode's characters can be readied.
			var fits: bool = Data.fixed_book(sel["wiz"]).is_empty() or Data.selectable(sel["wiz"], s["mode"])
			sel["ready"] = not sel["ready"] and sel["colors"] != 0 and fits
		if sel["ready"]:
			continue
		if InputBits.just_pressed(inp, pr, InputBits.LEFT):
			sel["cur"] = (sel["cur"] + Data.mode_colors(s["mode"]).size() - 1) % Data.mode_colors(s["mode"]).size()
		if InputBits.just_pressed(inp, pr, InputBits.RIGHT):
			sel["cur"] = (sel["cur"] + 1) % Data.mode_colors(s["mode"]).size()
		if InputBits.just_pressed(inp, pr, InputBits.UP):
			sel["wiz"] = Data.step_character(sel["wiz"], -1, s["mode"])
			_apply_book(sel)
		if InputBits.just_pressed(inp, pr, InputBits.DOWN):
			sel["wiz"] = Data.step_character(sel["wiz"], 1, s["mode"])
			_apply_book(sel)
		if InputBits.just_pressed(inp, pr, InputBits.BTN_A) and Data.fixed_book(sel["wiz"]).is_empty():
			# The pick order matters: it's the order crystals feed the mana lines.
			var col: int = Data.mode_colors(s["mode"])[sel["cur"] % Data.mode_colors(s["mode"]).size()]
			var bit: int = 1 << col
			if sel["colors"] & bit:
				sel["colors"] &= ~bit
				sel["order"].erase(col)
			elif Data.color_count(sel["colors"]) < Data.max_colors(s["mode"]):
				sel["colors"] |= bit
				sel["order"].append(col)
	if s["sel"][0]["ready"] and s["sel"][1]["ready"]:
		_start_duel()


func _start_duel() -> void:
	s["duels"] += 1
	# The Winds of Fate: each direction's colourless cards (the same for both wizards), and where the
	# wind starts.
	s["winds"] = Data.winds_deal(FMath.hash2(s["duels"], s["frame"]))
	if s["mode"] in [Data.MODE_TRADITIONAL, Data.MODE_DUELYST, Data.MODE_SOUTH_PLUS] or Data.is_final():
		s["winds"] = []  # Traditional Battlegrounds has no Winds of Fate, nor (for now) the final game.
	s["wind"] = FMath.hash2(s["duels"], 9191) % Data.WIND_NAMES.size()
	s["wind_t"] = _wind_time()
	s["wind_at"] = s["frame"]
	s["wind_cards"] = _wind_cards(s["wind"])
	s["players"] = [_new_wizard(0), _new_wizard(1)]
	for i in 2:
		for n in Data.ENABLE_START:
			_enable(i, true)  # Enabling: three different cards to start with.
	s["cr"] = []
	s["shots"] = []
	s["shards"] = []
	s["strikes"] = []
	s["fx"] = []
	s["winner"] = -1
	s["time"] = Data.MATCH_FRAMES
	s["banner"] = [BANNER_READY, s["frame"] + 1]
	_set_phase(PH_INTRO)


func _new_wizard(i: int) -> Dictionary:
	var sel: Dictionary = s["sel"][i]
	var sp: Array = Data.SPAWNS[i]
	return {
		"x": sp[0] * ONE, "y": sp[1] * ONE, "face": 0 if i == 0 else 128,
		# A Duelyst general: 25 life, punches for 2 (its precon says so).
		"life": int(Data.precon(sel["wiz"]).get("life", Data.START_LIFE)),
		"punch_bonus": int(Data.precon(sel["wiz"]).get("punch", Data.ATTACK_DAMAGE)) - Data.ATTACK_DAMAGE,
		# One mana line per colour, in pick order: mana, maximum and refill timer for each.
		"lines": sel["order"].duplicate(), "mana": _zeros(sel["order"].size()),
		# Traditional: every colour line goes up to 12 (crystals keep coming until they all have).
		"trad": s["mode"] == Data.MODE_TRADITIONAL,
		"max_mana": _zeros(sel["order"].size()), "mana_t": _zeros(sel["order"].size()),
		# Large mana crystal on this wizard's half: [x, y], or [] while the next one is on its way.
		"crystal": _crystal_spot(i, 0) + [0, 0], "crystal_t": 0, "crystals": 0,
		"st": ST_IDLE, "st_t": 0, "cd": 0, "inv": 0, "hurt": 0,
		"shield": 0, "frozen": 0, "hit": false, "line_t": 0,
		# Running counts other cards can use: creatures of yours that have died, and non-creature
		# spells (sorceries and enchantments) you've cast.
		"deaths": 0, "spells": 0,
		# Creature cards of this wizard's that have died this duel (World Ravager is cheaper after).
		"died": [],
		# This wizard's graveyard, most recent last: creatures that died, sorceries once they've gone
		# off, enchantments and equipment once they've gone (Avatar of Elves, Tarmogoyf).
		"graveyard": [],
		# The spell book cards (as in the book, not their forms) this wizard has cast this duel.
		"played": [],
		# When this wizard started casting their recent spells (frames, for Storm), and the copies
		# the Storm spell being cast will make.
		"cast_log": [], "storm": 0,
		# The card this wizard last started casting (the version cast, for Thoughtseize), or -1.
		"last_cast": -1,
		# Cards whose item broke and whose slot now casts what they break into (Dwarven War Axe).
		"broke": [],
		# The Remembrance pile: cards put out of the graveyard's reach for good (Dwarvish Remembrance,
		# dead Dwarven Cavalry).
		"remembrance": [],
		# Flip cards (book ids) whose slot is on its other side right now.
		"flipped": [],
		# Multani's Arm: the [player, book card] pairs it noted when cast that haven't been cast since.
		"arm_left": [],
		# Which of Multani's shields (Data.MULTANI_CYCLE) the cycle slot casts next: a random one to
		# start, moving on one with each creature summoned until one of them is first cast.
		"multani_k": FMath.hash2(s["frame"] + 31 * i, 9191 + s["duels"]) % Data.MULTANI_CYCLE.size(),
		"multani_cast": false,
		# Frames left of a Serenity cast on this wizard: their podium enchantments do nothing.
		"serene": 0,
		# The different creature cards this wizard has summoned (Avatar of Spring counts them).
		"summoned": [],
		# Legendary cards this wizard has played (non-elusive ones can't be played again).
		"legends": [],
		# After their season's Avatar, the Winds only offer its Warden until one dies.
		"warden_lock": false,
		# Avatar of Elves' cycle: 0 = her slot casts her, 1 = Elvish Memory / shards; whether she has
		# died since, the shards cast, and the shard the last Memory dealt (-1 none).
		"eav": 0, "eav_died": false, "eav_cast": [], "eav_next": -1,
		"dvx": 0, "dvy": 0, "block_t": 0, "dshield": false, "aura": 0, "aura_t": 0, "cast": -1, "cast_up": false, "cast_t": 0, "cast_len": 0, "cast_x": 0, "cast_maxed": false,
		"book": Data.book_for(sel["wiz"], sel["order"]), "menu": MENU_TOP, "page": 0, "pages": [0, 0, 0], "ench": [],
		# Podiums the enemy's Elvish Tranquility has taken (nothing can go on them).
		"sealed": [],
		"winds": s["wind_cards"].duplicate(),
		"colors": sel["colors"], "wiz": sel["wiz"], "season": sel.get("season", 0),
	}


static func _zeros(n: int) -> Array:
	var a := []
	a.resize(n)
	a.fill(0)
	return a


func _check_end() -> void:
	var ps: Array = s["players"]
	var dead0: bool = ps[0]["life"] <= 0
	var dead1: bool = ps[1]["life"] <= 0
	# Test of Endurance (either side's): 50 life (life plus aura) wins.
	var goal := 0
	for k in 2:
		for e in ps[k]["ench"]:
			if Data.CARDS[e[0]]["fx"] == Data.FX_ENDURANCE and not ench_off(k, e):
				goal = Data.CARDS[e[0]]["v"]
	if goal > 0 and not (dead0 or dead1):
		var won0: bool = ps[0]["life"] + ps[0]["aura"] >= goal
		var won1: bool = ps[1]["life"] + ps[1]["aura"] >= goal
		if won0 or won1:
			dead0 = won1 and not won0
			dead1 = won0 and not won1
			if won0 and won1:
				dead0 = true
				dead1 = true
	if dead0 or dead1:
		s["winner"] = -1 if dead0 and dead1 else (1 if dead0 else 0)
		s["banner"] = [BANNER_KO, s["frame"]]
		_set_phase(PH_RESULT)
	elif s["time"] <= 0:
		var a: int = ps[0]["life"]
		var b: int = ps[1]["life"]
		s["winner"] = -1 if a == b else (0 if a > b else 1)
		s["banner"] = [BANNER_TIME, s["frame"]]
		_set_phase(PH_RESULT)


# --- The court ---

## True if (x) in sub units is on player i's half.
static func on_own_side(i: int, x: int) -> bool:
	var net := Data.ARENA_W * ONE / 2
	return x < net if i == 0 else x >= net


## Keeps x on player i's half, `r` sub units clear of the net.
static func clamp_to_side(i: int, x: int, r: int) -> int:
	var net := Data.ARENA_W * ONE / 2
	return mini(x, net - r) if i == 0 else maxi(x, net + r)


# --- World ---

func _tick_world(inputs: PackedInt32Array, prev: Array) -> void:
	if s["players"].is_empty():
		return
	for i in 2:
		_tick_wizard(i, inputs[i], prev[i])
	var crs: Array = s["cr"]
	var k := 0
	while k < crs.size():
		_tick_creature(crs[k])
		k += 1
	# Corpses whose time is up leave play.
	for j in range(crs.size() - 1, -1, -1):
		var c: Dictionary = crs[j]
		if c["st"] == CR_DEAD and c["st_t"] >= CORPSE_FRAMES and not _will_return(c):
			crs.remove_at(j)
	_tick_shots()
	_separate()
	if s["phase"] == PH_FIGHT:
		for i in 2:
			_tick_crystal(i, s["players"][i])
		_tick_shards()
		_tick_strikes()
		_tick_wind()


# --- Wizards ---

func _tick_wizard(i: int, inp: int, pr: int) -> void:
	var p: Dictionary = s["players"][i]
	if p["st"] == ST_DEAD:
		p["st_t"] += 1
		return
	if s["frame"] % Data.WIZ_TURN == 0:
		if not p["ench"].is_empty():
			_artifact_effects(i, "every_turn")  # Coldbiter, Dawn's Eye: the end of the general's "turn".
		for o in s["cr"].duplicate():
			if o["own"] == i and _alive(o) and Data.CARDS[o["card"]].has("every_turn"):
				_duelyst_effects(i, o, Data.CARDS[o["card"]]["every_turn"])  # Obelysks, Bloodfire Totem.
	if int(p.get("doom_at", 0)) > 0 and s["frame"] >= int(p["doom_at"]):
		p["doom_at"] = 0
		_lose_life(p, p["life"])  # Doom.
		if p["st"] == ST_DEAD:
			return
	for key in ["inv", "cd", "shield", "frozen", "hurt", "serene"]:
		if p[key] > 0:
			p[key] -= 1
	if p.get("stretch", 0) > 0:
		# Time Stretch: stopped in time. No moving or acting, no mana refill, its enchantments wait
		# and the spell being cast waits too (it carries on afterwards).
		p["stretch"] -= 1
		return
	if s["phase"] == PH_FIGHT:
		# Aura above a life + aura total of AURA_FREE_TOTAL fades, faster the more there is (A aura: 1
		# every AURA_DECAY / A frames); guarding holds it.
		if p["aura"] > 0 and p["life"] + p["aura"] > Data.AURA_FREE_TOTAL and p["st"] != ST_BLOCK:
			p["aura_t"] += p["aura"]
			if p["aura_t"] >= Data.AURA_DECAY:
				p["aura_t"] -= Data.AURA_DECAY
				p["aura"] -= 1
		elif p["aura"] <= 0 or p["life"] + p["aura"] <= Data.AURA_FREE_TOTAL:
			p["aura_t"] = 0
		# Passive refill of each line, only up to its maximum (paused while guarding).
		_tick_feat(p)
		for k in p["lines"].size():
			if p["st"] == ST_BLOCK or k == feat_line(p):
				continue
			if p["mana"][k] < p["max_mana"][k]:
				p["mana_t"][k] += 1
				if p["mana_t"][k] >= trickle_frames(p, k):
					p["mana_t"][k] = 0
					p["mana"][k] += 1
			else:
				p["mana_t"][k] = 0
		_tick_enchantments(i, p)
		_tick_line(i, p)
		if p["st"] == ST_DEAD:
			return
	if p["frozen"] > 0:
		return
	# The press that opens a category mustn't also cast from it.
	var opened: bool = s["phase"] == PH_FIGHT and _tick_menu(p, inp, pr)
	var threat := _threat_pos(i)
	var want := FMath.angle_of(threat[0] - p["x"], threat[1] - p["y"])
	p["st_t"] += 1
	# A spell being cast: hands up while it charges, then it goes off (the wizard keeps walking).
	if p["cast"] >= 0:
		p["cast_t"] += 1
		if p["cast_t"] >= p["cast_len"]:
			var id: int = p["cast"]
			p["cast"] = -1
			p["cast_end_f"] = s["frame"]  # For the View: the spell's release.
			_sorcery_now = Data.CARDS[id]["k"] == Data.SORCERY
			_spell_colors = Data.card_colors(id)
			_spell_cost = p.get("cast_paid", 0) if _sorcery_now else 0
			p["guard_held"] = (inp & InputBits.BLOCK) != 0  # Multani's Hand: guard held as it lands.
			var before := _spell_marks()
			_resolve(i, p, id)
			_stagger_changed(before)
			p["cast_runic"] = false
			p["cast_en"] = 0  # An enabled sorcery / enchantment just uses it up (nothing more, for now).
			_spell_cost = 0
			_spell_colors = []
			p["guard_held"] = false
			_sorcery_now = false
			if Data.CARDS[id]["k"] == Data.SORCERY:
				p["graveyard"].append(id)  # A sorcery goes to the graveyard once it's gone off.
	_tick_charge(i, p, inp, want)
	var casting: bool = p["cast"] >= 0 or not p.get("charge", []).is_empty()
	match p["st"]:
		ST_IDLE, ST_WALK, ST_BLOCK:
			var act_inp: int = inp & ~(InputBits.BTN_X | InputBits.BTN_A | InputBits.BTN_B) if opened else inp
			if casting:
				act_inp &= InputBits.DIRS  # Hands are busy: walking only.
			if _try_actions(i, p, act_inp, pr, want):
				return
			var blocking := (act_inp & InputBits.BLOCK) != 0
			p["st"] = ST_BLOCK if blocking else ST_IDLE
			# The shield drains mana slowly: 1 for every BLOCK_DRAIN_FRAMES it's held, counted across
			# blocks (raising it is free, and tapping it doesn't dodge the cost).
			if blocking and s["phase"] == PH_FIGHT:
				p["block_t"] += 1
				if p["block_t"] >= Data.BLOCK_DRAIN_FRAMES:
					p["block_t"] = 0
					_drain_one_mana(p)
			if _walk(p, act_inp, (Data.BLOCK_SPEED if blocking else Data.WIZ_SPEED) * _speed_tenths(i) / 10) and not blocking:
				p["st"] = ST_WALK
			p["face"] = FMath.turn_toward(p["face"], want, 14)
		ST_ATTACK:
			# Punching doesn't stop the wizard walking.
			_walk(p, inp, Data.WIZ_SPEED * _speed_tenths(i) / 10)
			if p["st_t"] == 1:
				p["face"] = want
			if p["st_t"] == Data.ATTACK_HIT_AT:
				_melee(i, p)
			if p["st_t"] >= Data.ATTACK_FRAMES:
				_to_idle(p)
		ST_DODGE:
			var k: int = Data.DODGE_FRAMES - p["st_t"]
			p["x"] += p["dvx"] * k / Data.DODGE_FRAMES
			p["y"] += p["dvy"] * k / Data.DODGE_FRAMES
			if p["st_t"] >= Data.DODGE_FRAMES:
				p["cd"] = Data.DODGE_COOLDOWN
				_to_idle(p)
		ST_STUN:
			if p["st_t"] >= Data.STUN_FRAMES:
				_to_idle(p)
	_clamp_pos(p, Data.WIZ_R)


## Wizard i's walking speed in tenths of normal: -1 (10%) for each "slow" on their enchantments.
func _speed_tenths(i: int) -> int:
	return maxi(10 - ench_field(i, "slow") + ench_field(i, "fast"), 3)


## The sum of field `key` over player i's enchantments and equipment (Winds of Fate cards: "armor",
## "slow", "block_heal"...).
func ench_field(i: int, key: String) -> int:
	var n := 0
	for e in s["players"][i]["ench"]:
		if not ench_off(i, e):
			n += int(Data.CARDS[e[0]].get(key, 0))
	return n


## True while player i's enchantment entry e is switched off by Serenity (podium enchantments only;
## equipment keeps working).
func ench_off(i: int, e: Array) -> bool:
	return s["players"][i].get("serene", 0) > 0 and not Data.is_equipment(e[0])


## What card id costs player i right now: its cost, +1 per "sorc_tax" in play (either side) for a
## sorcery.
func cost_of(i: int, id: int) -> int:
	return Data.CARDS[id]["cost"] + _cost_mod(i, id)


## How much more (or, negative, less) card id costs player i than its printed cost: a sorcery tax
## in play (Fate Enchantment 3), or a "behind" price (Avatar of Might costs 2 while the enemy has 4
## or more creatures more than i).
func _cost_mod(i: int, id: int) -> int:
	var cd: Dictionary = Data.CARDS[id]
	var mod := 0
	if cd["k"] == Data.SORCERY:
		mod += ench_field(0, "sorc_tax") + ench_field(1, "sorc_tax")
	if cd["fx"] == Data.FX_SEAS:
		mod += cd["v"] * count_enchantment(i, Data.FX_SEAS)  # Spreading Seas: 2, 4, 6.
	if cd.has("behind") and _count_creatures(1 - i) - _count_creatures(i) >= cd["behind"][0]:
		mod += cd["behind"][1] - cd["cost"]
	if cd.has("cost_dead") and id in s["players"][i].get("died", []):
		mod += cd["cost_dead"] - cd["cost"]  # World Ravager: cheaper once one of yours has died.
	var me_p: Dictionary = s["players"][i]
	if cd.has("charge_from") and Data.is_charge(id, s["mode"]):
		mod += int(cd["charge_from"]) - int(cd["cost"])  # A charged creature starts cheaper (Magma Giant: 3).
	mod += int(me_p.get("tax_next_%d" % int(cd["k"]), 0))  # Despair / Hate Grudge on us.
	if cd.get("giant", false):
		mod -= mini(me_p.get("cast_types", []).size(), int(cd["cost"]) - 1)  # A Giant: 1 less per type cast.
	if int(cd.get("legend_discount", 0)) > 0:
		# High King of Memory: 2 less for each different legendary creature of ours that has died.
		var dead := 0
		for did in me_p.get("died", []):
			if Data.CARDS[did].get("unique", false) or Data.CARDS[did].get("legend", false):
				dead += 1
		mod -= mini(dead * int(cd["legend_discount"]), cd["cost"])
	if cd["k"] == Data.CREATURE and next_stacks(me_p, "devourer") > 0:
		mod = 1 - cd["cost"]  # Arcane Devourer: the next creature costs 1.
	if cd["k"] == Data.CREATURE and int(cd.get("backstab", 0)) > 0:
		mod -= mini(next_stacks(me_p, "waltz"), cd["cost"] + mod)  # Shadow Waltz: 1 less a stack.
	if cd["k"] == Data.CREATURE:
		mod -= mini(2 * next_stacks(me_p, "darkfire"), cd["cost"] + mod)  # Darkfire Sacrifice.
	if cd["k"] == Data.SORCERY and cd.get("duelyst", false):
		mod += _aura_count(i, "spell_tax")  # Circulus.
		if _aura_count(i, "seraph") > 0 and s["frame"] - int(me_p.get("seraph_at", -99999)) >= Data.WIZ_TURN:
			mod -= mini(_aura_count(i, "seraph"), cd["cost"] + mod)  # Ghost Seraphim: the first one every 8 s.
		mod -= mini(next_stacks(me_p, "vortex"), cd["cost"] + mod)  # Mana Vortex.
		mod -= mini(_aura_count(i, "sarugi"), cd["cost"] + mod)  # Second-sword Sarugi.
		if s["frame"] < int(me_p.get("tax_until", 0)):
			mod += 2  # Keshrai Fanblade (on us).
	if cd["k"] == Data.CREATURE:
		mod -= mini(2 * next_stacks(me_p, "flash"), cd["cost"] + mod)  # Flash Reincarnation: 2 less a stack.
	if cd.get("mandrake", 0) > 0:
		# Mandrake: 1 less for each creature anyone has cast since i last cast it.
		var since: int = int(s.get("cr_cast", 0)) - int(s["players"][i].get("mandrake_at", 0))
		mod -= mini(since, cd["cost"] + mod)
	if cd["k"] == Data.CREATURE and cd.get("duelyst", false):
		# Kujata: 1 less for each of ours in play (never below 0).
		var kujatas := 0
		for c in s["cr"]:
			if c["own"] == i and _alive(c) and Data.CARDS[c["card"]].get("kujata", 0) > 0:
				kujatas += 1
		mod -= mini(kujatas, cd["cost"] + mod)
	return mod


## Moves wizard p by the stick in `inp` at `speed` (diagonals scaled down). True if it moved.
func _walk(p: Dictionary, inp: int, speed: int) -> bool:
	var dx := InputBits.axis_x(inp)
	var dy := InputBits.axis_y(inp)
	if dx == 0 and dy == 0:
		return false
	if dx != 0 and dy != 0:
		speed = speed * 181 / 256
	p["x"] += dx * speed
	p["y"] += dy * speed
	return true


func _to_idle(p: Dictionary) -> void:
	p["st"] = ST_IDLE
	p["st_t"] = 0


## Standing on the enemy's half burns: the first point goes after a moment, then one every
## LINE_EVERY frames until the wizard steps back.
func _tick_line(i: int, p: Dictionary) -> void:
	if on_own_side(i, p["x"]):
		p["line_t"] = 0
		return
	p["line_t"] += 1
	if p["line_t"] % Data.LINE_EVERY == 10:
		_lose_life(p, Data.LINE_DAMAGE)
		_fx(p["x"], p["y"], FX_BURN, -1)


func _lose_life(p: Dictionary, n: int) -> void:
	p["life"] = maxi(p["life"] - n, 0)
	if p["life"] <= 0 and ench_field(s["players"].find(p), "no_die") > 0:
		p["life"] = 1  # Eternal Heart.
	if p["life"] <= 0:
		_zir_saves(s["players"].find(p))
	p["hurt"] = 12
	if p["life"] <= 0:
		p["st"] = ST_DEAD
		p["st_t"] = 0


## The spell menu: at the top, X / A / B open a category (on the page it was last left on); inside
## one, LT / RT flip pages and Y goes back up. Casting from an open category is in _try_actions (it needs a
## free state). True if a category was opened this frame.
func _tick_menu(p: Dictionary, inp: int, pr: int) -> bool:
	if p["menu"] == MENU_TOP:
		for k in Data.SLOTS:
			if InputBits.just_pressed(inp, pr, InputBits.SLOT_BUTTONS[k]) and not p["book"][k].is_empty():
				p["menu"] = k
				p["page"] = p["pages"][k] % pages_of(p, k)  # Where it was left.
				return true
		if InputBits.just_pressed(inp, pr, InputBits.BTN_Y) and not p["winds"].is_empty():
			p["menu"] = MENU_WINDS
			p["page"] = 0
			return true
	elif InputBits.just_pressed(inp, pr, InputBits.BTN_Y):
		p["menu"] = MENU_TOP
	elif InputBits.just_pressed(inp, pr, InputBits.PAGE_L) or InputBits.just_pressed(inp, pr, InputBits.PAGE_R):
		var pages: int = pages_of(p, p["menu"])
		var step := 1 if InputBits.just_pressed(inp, pr, InputBits.PAGE_R) else pages - 1
		p["page"] = (p["page"] + step) % pages
		if p["menu"] != MENU_WINDS:
			p["pages"][p["menu"]] = p["page"]  # Remembered for the next time it's opened.
	return false


## Pages of cards in category `cat` (1 or 2).
static func pages_of(p: Dictionary, cat: int) -> int:
	if cat == MENU_WINDS:
		return 1
	return maxi(1, (p["book"][cat].size() + Data.SLOTS - 1) / Data.SLOTS)


## True if lord card lord_id's +1/+1 covers creature card id: its "lord_tribes" (High King of the Pact:
## Ogres and Dwarves), else its tribe.
static func _lord_covers(lord_id: int, id: int) -> bool:
	for ty in Data.CARDS[lord_id].get("lord_tribes", [Data.tribe(lord_id)]):
		if Data.has_type(id, str(ty)):
			return true
	return false


## Plus South+ (the user's rule, 2026-11-27): Counterspell only counters sorceries; creatures (runic
## ones too) and enchantments can't be countered. Elsewhere it counters anything being cast.
func counterable(cast_id: int, counter_id: int) -> bool:
	if s["mode"] != Data.MODE_SOUTH_PLUS or Data.CARDS[counter_id]["fx"] != Data.FX_COUNTER:
		return true
	return Data.CARDS[cast_id]["k"] == Data.SORCERY


## A Plus South+ charge spell being held (p["charge"]): while its button is held, X goes up 1 every
## Data.CHARGE_FRAMES as far as the mana of its colour goes; let go and it's cast with X.
func _tick_charge(i: int, p: Dictionary, inp: int, want: int) -> void:
	var ch: Array = p.get("charge", [])
	if ch.is_empty():
		return
	if p["st"] in [ST_DEAD, ST_STUN] or p["cast"] >= 0 or s["phase"] != PH_FIGHT:
		p["charge"] = []
		return
	var id := slot_card(i, int(ch[0]), int(ch[1]))
	var cl := line_of(p, Data.CARDS[id]["c"]) if id >= 0 else -1
	var step := Data.charge_step(id)
	if cl < 0 or p["mana"][cl] < Data.charge_start(id):
		p["charge"] = []  # The mana's gone (a drain): nothing to cast.
		return
	ch[3] = mini(int(ch[3]), int(p["mana"][cl]) / step * step)  # (Missile: whole twos only.)
	if inp & InputBits.SLOT_BUTTONS[int(ch[2])]:
		ch[4] = int(ch[4]) + 1
		if int(ch[4]) % Data.CHARGE_FRAMES == 0 and int(ch[3]) + step <= int(p["mana"][cl]):
			ch[3] = int(ch[3]) + step
		return
	_start_cast(i, p, int(ch[0]), int(ch[1]), want)
	p["charge"] = []


## Cast, attack or dodge from a free state. True if one started.
func _try_actions(i: int, p: Dictionary, inp: int, pr: int, want: int) -> bool:
	if s["phase"] != PH_FIGHT:
		return false
	if InputBits.just_pressed(inp, pr, InputBits.DODGE) and p["cd"] <= 0:
		var dx := InputBits.axis_x(inp)
		var dy := InputBits.axis_y(inp)
		var a: int = FMath.angle_of(dx, dy) if (dx != 0 or dy != 0) else (p["face"] + 128) & 255
		p["dvx"] = FMath.cos_a(a) * Data.DODGE_SPEED / TRIG * 2
		p["dvy"] = FMath.sin_a(a) * Data.DODGE_SPEED / TRIG * 2
		p["st"] = ST_DODGE
		p["st_t"] = 0
		p["inv"] = Data.DODGE_INV
		return true
	if p["menu"] != MENU_TOP:
		for k in Data.SLOTS:
			var slot: int = p["page"] * Data.SLOTS + k
			if InputBits.just_pressed(inp, pr, InputBits.SLOT_BUTTONS[k]) and can_cast(i, p["menu"], slot):
				if Data.is_charge(slot_card(i, p["menu"], slot), s["mode"]):
					# Plus South+ charge spell: [menu, slot, button, X, frames held]; cast on release.
					p["charge"] = [p["menu"], slot, k, Data.charge_start(slot_card(i, p["menu"], slot)), 0]
					return true
				_start_cast(i, p, p["menu"], slot, want)
				return true
	if InputBits.just_pressed(inp, pr, InputBits.ATTACK):
		p["st"] = ST_ATTACK
		p["st_t"] = 0
		p["hit"] = false
		return true
	return false


## Where the wizard looks: the nearest enemy creature close by, else the enemy wizard.
func _threat_pos(i: int) -> Array:
	var p: Dictionary = s["players"][i]
	var c := _nearest_creature(p["x"], p["y"], 1 - i, Data.THREAT_RANGE * ONE, false)
	if not c.is_empty():
		return [c["x"], c["y"]]
	var o: Dictionary = s["players"][1 - i]
	return [o["x"], o["y"]]


func _melee(i: int, p: Dictionary) -> void:
	_sentinel_check(1 - i, "attack", {})  # The enemy's "General attacks" Sentinels.
	var reach := Data.ATTACK_REACH * ONE
	var o: Dictionary = s["players"][1 - i]
	var dmg: int = punch_damage(i)
	if s["frame"] < int(p.get("double_until", 0)):
		dmg *= 2  # Drogon's Blood Surge.
	var killed := false
	var dealt := 0
	var target := _punch_target(i, p)
	if not target.is_empty():
		_wear_artifacts_on(p, "wear_punch")  # The Book of Tranquility wears when you hit something.
	if target.is_empty() and _punch_crystal(i, p):
		pass  # Only with nothing else in reach: the punch went into our crystal (it turned colour).
	if not target.is_empty() and not target.has("card"):
		var before: int = o["life"]
		if hurt_wizard(1 - i, dmg, p["x"], p["y"], true, false, 0, -1, i):
			_push(o, p, Data.ATTACK_PUSH)
			killed = o["st"] == ST_DEAD
		dealt += before - o["life"]
		p["hit"] = true
	if target.has("card") and _alive(target):
		var c: Dictionary = target
		var cdmg: int = dmg * (2 if s["frame"] < int(p.get("psionic_until", 0)) else 1)
		if c["own"] != i and c["st"] == CR_FIGHT:
			cdmg += ench_field(i, "gen_backstab")  # Mask of Shadows: one busy fighting something else.
		if c["own"] != i and c["frozen"] > 0 and ench_field(i, "shatter_hit") > 0:
			_kill_creature(c, -1, false)  # Iceshatter Gauntlet: a stunned one shatters.
		else:
			dealt += hurt_creature(c, cdmg, -1, i)
		if c["own"] != i and not _alive(c):
			s["last_victim"] = c["card"]
			_artifact_effects(i, "on_kill", c)  # White Asp: a Wall where it fell.
		_push(c, p, Data.ATTACK_PUSH)
		if c["own"] != i and _alive(c):
			_artifact_punch(i, c)
		if role_of(c) != Data.ATTACKER:
			# A defender or backliner stays where it was pushed (until it re-forms).
			_clamp_pos(c, _radius(c) / ONE)
			c["hx"] = c["x"]
			c["hy"] = c["y"]
		p["hit"] = true
		killed = killed or not _alive(c)
	if dealt > 0 and ench_field(i, "lifesteal") > 0:
		# A lifesteal weapon: the punch heals the wizard for what it dealt.
		_gain_life(p, dealt)
		_fx(p["x"], p["y"], FX_HEAL, -1)
	if killed and ench_field(i, "kill_heal") > 0:
		# Spectral Blade: a kill heals.
		_gain_life(p, ench_field(i, "kill_heal"))
		_fx(p["x"], p["y"], FX_HEAL, -1)
	if dealt > 0:
		_artifact_effects(i, "on_hit")  # Horn of the Forsaken.
	if killed and ench_field(i, "kill_crystal") > 0:
		# A kill with this weapon: a large crystal's worth.
		_fx(p["x"], p["y"], FX_ORB, -1)
		_gain_crystal(p)
	if p["hit"]:
		p["next_punch"] = 0  # Overload: used up.
		var weapon := item_of(p, Data.FX_WEAPON)
		if not weapon.is_empty() and not Data.CARDS[weapon[0]].get("wear_on_hit", 0):
			_wear(p, Data.FX_WEAPON)  # A weapon with durability uses one up on a hit.


## What player i's punch hits: one thing only. The closest enemy (general or creature) in front of
## them; with no enemy there, the closest of their own creatures (you can punch them if you want).
## {} if nothing is in reach.
func _punch_target(i: int, p: Dictionary) -> Dictionary:
	var reach := Data.ATTACK_REACH * ONE
	var o: Dictionary = s["players"][1 - i]
	for mine in [false, true]:
		var best := {}
		var best_d := -1
		if not mine and o["st"] != ST_DEAD and _in_arc(p, o["x"], o["y"], reach + Data.WIZ_R * ONE):
			best = o
			best_d = FMath.dist2(p["x"], p["y"], o["x"], o["y"])
		for c in s["cr"]:
			if _alive(c) and (c["own"] == i) == mine and _in_arc(p, c["x"], c["y"], reach + _radius(c)):
				var d := FMath.dist2(p["x"], p["y"], c["x"], c["y"])
				if best_d < 0 or d < best_d:
					best = c
					best_d = d
		if not best.is_empty():
			return best
	return {}


func _in_arc(p: Dictionary, x: int, y: int, reach: int) -> bool:
	if FMath.dist2(p["x"], p["y"], x, y) > reach * reach:
		return false
	var a := FMath.angle_of(x - p["x"], y - p["y"])
	return absi(FMath.angle_diff(p["face"], a)) <= Data.ATTACK_ARC or FMath.dist2(p["x"], p["y"], x, y) < (30 * ONE) * (30 * ONE)


func _push(target: Dictionary, from: Dictionary, amount: int) -> void:
	var u := FMath.unit(target["x"] - from["x"], target["y"] - from["y"])
	target["x"] += u[0] * amount / TRIG
	target["y"] += u[1] * amount / TRIG


## p's equipped item in slot fx (FX_WEAPON / FX_ARMOR / FX_SHIELD_ITEM) as its enchantment entry, or [].
static func item_of(p: Dictionary, fx: int) -> Array:
	for e in p["ench"]:
		if Data.CARDS[e[0]]["fx"] == fx:
			return e
	return []


## The item in slot fx was used: if it has durability it loses 1, and breaks at 0.
func _wear(p: Dictionary, fx: int) -> void:
	var e := item_of(p, fx)
	if e.is_empty() or not Data.CARDS[e[0]].has("dur"):
		return
	e[2] -= 1
	if e[2] <= 0:
		p["ench"].erase(e)
		p["graveyard"].append(e[0])  # Broken.
		if Data.CARDS[e[0]].has("breaks_id") and not e[0] in p["broke"]:
			p["broke"].append(e[0])  # Dwarven Artifact: its slot is the War Axe from now on.
		_fx(p["x"], p["y"], FX_BURN, -1)


## Multani's Arm hits back for n at the creature (src_id) behind the guarded hit. Only creatures:
## a wizard's punch or spell is still cut down, but nothing goes back at the wizard.
func _arm_hit_back(i: int, n: int, src_id: int, _src_wiz: int) -> void:
	if n <= 0:
		return
	var c := find_creature(src_id) if src_id >= 0 else {}
	if not c.is_empty() and _alive(c):
		hurt_creature(c, n, -1, i)


## Multani's Arm's number for player i: the cards in both wizards' spell books (not the Winds) noted
## when their Arm was cast that haven't been cast since.
func arm_count(i: int) -> int:
	return s["players"][i].get("arm_left", []).size()


## The Dwarven Artifact's number: half (rounded down) the cards in both wizards' spell books (not the
## Winds) not cast yet this duel.
func dwarf_arm_count() -> int:
	var n := 0
	for pl in s["players"]:
		for cat in 3:
			for id in pl["book"][cat]:
				if not id in pl.get("played", []):
					n += 1
	return n / 2


## The number shown on player i's shield, if it's one with a number (Multani's Arm, the Dwarven
## Artifact), else -1.
func shield_number(i: int) -> int:
	var sh := item_of(s["players"][i], Data.FX_SHIELD_ITEM)
	if sh.is_empty():
		return -1
	if Data.CARDS[sh[0]].get("arm", 0):
		return arm_count(i)
	if Data.CARDS[sh[0]].get("dwarf_arm", 0):
		return dwarf_arm_count()
	return -1


## Deals damage to wizard i from (sx, sy). Returns true if it connected (hit, blocked or absorbed),
## false if it missed (dodging, already down). `sure` hits through a dodge (targeted spells
## never miss). A block facing it halves `blockable` damage, rounded down. `aura_bonus` is extra
## damage that only counts against aura (a creature's base power counts double there).
## `src_id` / `src_wiz`: the creature or wizard behind the hit, for Multani's Arm to hit back.
func hurt_wizard(i: int, dmg: int, sx: int, sy: int, blockable: bool, sure := false, aura_bonus := 0, src_id := -1, src_wiz := -1) -> bool:
	var p: Dictionary = s["players"][i]
	if p["st"] == ST_DEAD or (p["inv"] > 0 and not sure):
		return false
	dmg = _divine(dmg)
	if p["shield"] > 0:
		_fx(p["x"], p["y"], FX_BLOCK, Data.WHITE)
		return true
	var guarded := false
	if blockable and p["st"] == ST_BLOCK and p["frozen"] <= 0:
		var a := FMath.angle_of(sx - p["x"], sy - p["y"])
		if absi(FMath.angle_diff(p["face"], a)) <= block_arc(i):
			_fx((p["x"] + sx) / 2, (p["y"] + sy) / 2, FX_BLOCK, -1)
			p["guard_hit"] = s["frame"]  # Shielded this frame (No Mercy lets the attacker off).
			_wear_artifacts_on(p, "wear_guard")  # The Book of Tranquility wears when you block.
			var heal := ench_field(i, "block_heal")
			if heal > 0:
				_gain_life(p, heal)
				_fx(p["x"], p["y"], FX_HEAL, -1)
			var sh_item := item_of(p, Data.FX_SHIELD_ITEM)
			if not sh_item.is_empty() and Data.CARDS[sh_item[0]].get("shoulder", 0) and dmg > 0:
				# Multani's Shoulder: twice the incoming hit as green mana now, up to the maximum.
				var line := line_of(p, Data.GREEN)
				if line >= 0:
					p["mana"][line] = mini(p["mana"][line] + dmg * 2, p["max_mana"][line])
					_fx(p["x"], p["y"], FX_MANA, Data.GREEN)
				_wear(p, Data.FX_SHIELD_ITEM)
			if not sh_item.is_empty() and Data.CARDS[sh_item[0]].get("nullify", 0) > 0 and dmg > 0:
				# A nullifying shield: the blocked hit does nothing, and the shield wears.
				_wear(p, Data.FX_SHIELD_ITEM)
				return true
			dmg /= 2
			aura_bonus /= 2
			if not sh_item.is_empty() and Data.CARDS[sh_item[0]].get("arm", 0) > 0:
				# Multani's Arm: N off the hit and N back at whoever dealt it; it wears.
				var n := arm_count(i)
				dmg = maxi(dmg - n, 0)
				aura_bonus = maxi(aura_bonus - n, 0)
				_wear(p, Data.FX_SHIELD_ITEM)
				_arm_hit_back(i, n, src_id, src_wiz)
			elif not sh_item.is_empty() and Data.CARDS[sh_item[0]].get("dwarf_arm", 0) > 0 and src_id >= 0:
				# The Dwarven Artifact: only a creature's hit; N off it, N back at it, and it wears.
				var n := dwarf_arm_count()
				dmg = maxi(dmg - n, 0)
				aura_bonus = maxi(aura_bonus - n, 0)
				_wear(p, Data.FX_SHIELD_ITEM)
				_arm_hit_back(i, n, src_id, src_wiz)
			if dmg <= 0:
				return true
			guarded = true  # Some got through, but the shield stays up (no stun).
	if not guarded and dmg > 0 and _ink_shield(i, p, dmg):
		return true  # Ink Shield took the whole hit.
	dmg -= item_amount(i, Data.FX_ARMOR) + ench_field(i, "armor")
	var armor := item_of(p, Data.FX_ARMOR)
	if dmg > 0 and not armor.is_empty() and Data.CARDS[armor[0]].get("absorb", 0) > 0:
		# Absorbing armor soaks up to its amount of this hit, and wears.
		dmg = maxi(dmg - Data.CARDS[armor[0]]["absorb"], 0)
		_wear(p, Data.FX_ARMOR)
	if dmg > 0 and p["dshield"]:
		# Divine shield: this hit does nothing, and the shield is gone.
		p["dshield"] = false
		_fx(p["x"], p["y"], FX_BLOCK, Data.WHITE)
		return true
	if dmg <= 0:
		_fx(p["x"], p["y"], FX_BLOCK, -1)  # The armor took it all.
		return true
	for slot in [Data.FX_WEAPON, Data.FX_ARMOR]:
		var worn := item_of(p, slot)
		if not worn.is_empty() and Data.CARDS[worn[0]].get("wear_on_hit", 0):
			_wear(p, slot)  # Silver Sword / Mail: they wear when you're hit.
	if p["aura"] > 0:
		# Aura soaks up what it can; against it the hit counts aura_bonus more (creatures' base
		# power counts double), and whatever it can't stop gets through, up to the hit itself.
		var hit: int = dmg + aura_bonus
		var soak: int = mini(p["aura"], hit)
		p["aura"] -= soak
		dmg = mini(dmg, hit - soak)
		if dmg <= 0:
			_fx(p["x"], p["y"], FX_BLOCK, Data.BLUE)
			return true
	p["life"] -= dmg
	p["hurt"] = 12
	_fx(p["x"], p["y"], FX_HIT, -1)
	if p["life"] <= 0 and ench_field(i, "no_die") > 0:
		p["life"] = 1  # Eternal Heart.
	if p["life"] <= 0:
		_zir_saves(i)
	_twin_fang(i)
	_wear_artifacts(p)
	for r in s["cr"]:
		if r["own"] == i and _alive(r) and Data.CARDS[r["card"]].get("rancour", 0) > 0:
			r["pp"] = r.get("pp", 0) + dmg  # Rancour: as much attack as its general took.
	if p["life"] <= 0:
		p["life"] = 0
		p["st"] = ST_DEAD
		p["st_t"] = 0
		p["cast"] = -1
	elif p["frozen"] <= 0 and not guarded:
		# A hit stuns but doesn't stop a spell being cast.
		p["st"] = ST_STUN
		p["st_t"] = 0
		p["inv"] = maxi(p["inv"], Data.HIT_INV)
	return true


## Frames for p's mana line k to refill 1 (see Data.MANA_TRICKLE; the same for every line for now).
static func trickle_frames(_p: Dictionary, _k: int) -> int:
	return Data.MANA_TRICKLE


## Which of p's mana lines is colour c, or -1 if they don't play it.
static func line_of(p: Dictionary, c: int) -> int:
	return p["lines"].find(c)


## Bonus mana of colour c from cards (Llanowar Elves, Wild Growth): can go past the line's
## current maximum, up to the colour's cap (12 / colours). Nothing if the wizard doesn't play
## that colour.
## The amount of player i's equipped item in a slot (FX_WEAPON / FX_ARMOR / FX_SHIELD_ITEM), or 0.
func item_amount(i: int, fx: int) -> int:
	for e in s["players"][i]["ench"]:
		if Data.CARDS[e[0]]["fx"] == fx:
			var bonus := 0
			if Data.CARDS[e[0]].get("elf_scaling", 0):
				bonus = s["players"][i].get("silver", 0)
			elif Data.CARDS[e[0]].get("elf_mail", 0):
				bonus = s["players"][i].get("silver_mail", 0)
			return Data.CARDS[e[0]]["v"] + bonus
	return 0


## How far round player i's block reaches (angle units each side; 128 = all the way round).
func block_arc(i: int) -> int:
	return mini(Data.BLOCK_ARC + item_amount(i, Data.FX_SHIELD_ITEM) * 21, 128)


func _add_mana(p: Dictionary, c: int, n: int) -> void:
	var k := line_of(p, c)
	if k >= 0:
		p["mana"][k] = clampi(p["mana"][k] + n, 0, line_cap(p))


## Mono 12, two colours 6, three colours 4: the most one of p's colour lines can hold (12 each in
## Traditional).
static func line_cap(p: Dictionary) -> int:
	return Data.line_cap(p["lines"].size(), Data.MODE_TRADITIONAL if p.get("trad", false) else -1)


## How many large crystals p's duel has in all: 12, or 12 per colour in Traditional.
static func crystals_max(p: Dictionary) -> int:
	return Data.CRYSTALS_MAX * p["lines"].size() if p.get("trad", false) else Data.CRYSTALS_MAX


## Takes 1 mana from the fullest line (Hypnotic Specter, Hymn to Tourach).
func _drain_one_mana(p: Dictionary) -> void:
	var best := -1
	for k in p["mana"].size():
		if p["mana"][k] > 0 and (best < 0 or p["mana"][k] > p["mana"][best]):
			best = k
	if best >= 0:
		p["mana"][best] -= 1


## p's enchantments that stand on their podiums (everything but equipment), oldest first.
static func podium_enchantments(p: Dictionary) -> Array:
	return p["ench"].filter(func(e): return not Data.is_equipment(e[0]))


## The colour of each of p's podiums (see Data.ENCH_SLOTS): their pick order, the dominant (first)
## colour taking two when there are two colours.
static func podium_colors(p: Dictionary) -> Array:
	var lines: Array = p["lines"]
	if lines.is_empty():
		return []
	match lines.size():
		1:
			return [lines[0], lines[0], lines[0]]
		2:
			return [lines[0], lines[0], lines[1]]
	return lines.slice(0, Data.ENCH_SLOTS)


## p's podiums as [colour, enchantment entry or null, sealed]. An enchantment entry's 4th field is the
## podium it stands on (set by _enchant); any without one go on the first free podium that fits.
## Sealed podiums (taken by the enemy's Elvish Tranquility) hold nothing and take nothing.
static func podiums(p: Dictionary) -> Array:
	var out := []
	var colors := podium_colors(p)
	for k in colors.size():
		out.append([colors[k], null, k in p.get("sealed", [])])
	for e in podium_enchantments(p):
		if e.size() > 3 and e[3] >= 0 and e[3] < out.size() and out[e[3]][1] == null and not out[e[3]][2]:
			out[e[3]][1] = e
	for colorless in [false, true]:
		for e in podium_enchantments(p):
			var col: int = Data.CARDS[e[0]]["c"]
			if (col == Data.COLORLESS) != colorless or (e.size() > 3 and e[3] >= 0):
				continue
			for pd in out:
				if pd[1] == null and not pd[2] and (colorless or pd[0] == col):
					pd[1] = e
					break
	return out


## True if p has a free podium for an enchantment of colour c (any podium for colourless).
static func free_podium(p: Dictionary, c: int) -> bool:
	for pd in podiums(p):
		if pd[1] == null and not pd[2] and (pd[0] == c or c == Data.COLORLESS):
			return true
	return false


func total_mana(p: Dictionary) -> int:
	var n := 0
	for m in p["mana"]:
		n += m
	return n


# --- Enchantments ---

## Enchantments in play stay until dispelled: [card id, frames in play, creature id for Control
## Magic (else -1)].
func _tick_enchantments(i: int, p: Dictionary) -> void:
	_tick_enchantments_inner(i, p)
	_spell_colors = []


func _tick_enchantments_inner(i: int, p: Dictionary) -> void:
	var list: Array = p["ench"]
	for j in range(list.size() - 1, -1, -1):
		var e: Array = list[j]
		if ench_off(i, e):
			continue  # Serenity: it's paused.
		e[1] += 1
		var cd: Dictionary = Data.CARDS[e[0]]
		_spell_colors = Data.card_colors(e[0])  # (Protection from colours: Oversoul of Dusk.)
		match cd["fx"]:
			Data.FX_PESTILENCE:
				if not _any_creatures():
					# Like the card: it goes once there are no creatures left to feed it.
					_fx(p["x"], p["y"], FX_DRAIN, Data.BLACK)
					_dispel(i, j)
				elif e[1] % cd["v"] == 0:
					_fx(p["x"], p["y"], FX_WAVE, Data.BLACK)
					for c in s["cr"].duplicate():
						if _alive(c):
							hurt_creature(c, 1, -1, i)
					for k in 2:
						var w: Dictionary = s["players"][k]
						hurt_wizard(k, 1, w["x"], w["y"] - ONE, false)
			Data.FX_WILD_GROWTH:
				if e[1] % cd["v"] == 0:
					_add_mana(p, cd["c"], 1)
					_fx(p["x"], p["y"], FX_MANA, cd["c"])
			Data.FX_IVORY_TOWER:
				if e[1] % cd["v"] == 0:
					_gain_life(p, 1)
					_fx(p["x"], p["y"], FX_HEAL, Data.WHITE)
			Data.FX_GLARE:
				# Glare of Subdual: rests e[2] frames after going off; then the first enemy creature
				# on our half respawns, and so does our creature closest to it.
				if e[2] > 0:
					e[2] -= 1
				else:
					for c in s["cr"]:
						if c["own"] == 1 - i and _alive(c) and c["st"] in [CR_MOVE, CR_ATTACK, CR_FIGHT] and on_own_side(i, c["x"]):
							var mine := _nearest_creature(c["x"], c["y"], i, 1 << 40, false)
							_force_respawn(c)
							if not mine.is_empty() and mine["st"] in [CR_MOVE, CR_ATTACK, CR_FIGHT]:
								_force_respawn(mine)
							_fx(p["x"], p["y"], FX_WAVE, Data.WHITE)
							e[2] = cd["v"]
							break
			Data.FX_REGEN:
				if e[1] % cd["v"] == 0:
					for c in s["cr"]:
						if c["own"] == i and _alive(c) and c["dmg"] > 0:
							c["dmg"] -= 1
							_fx(c["x"], c["y"], FX_HEAL, Data.GREEN)


func _any_creatures() -> bool:
	for c in s["cr"]:
		if c["st"] != CR_DEAD:
			return true
	return false


## Enchantments in play on both sides, not counting equipment.
func _enchantments_in_play() -> int:
	var n := 0
	for pl in s["players"]:
		for e in pl["ench"]:
			n += int(not Data.is_equipment(e[0]))
	return n


func has_enchantment(i: int, fx: int) -> bool:
	return count_enchantment(i, fx) > 0


## The total amount of player i's enchantments with effect fx (each card's "amt", 1 if it has
## none): Crusade +1, Unholy Strength +2, a Workshop "+3/+3"...
func ench_amount(i: int, fx: int) -> int:
	var n := 0
	for e in s["players"][i]["ench"]:
		if Data.CARDS[e[0]]["fx"] == fx and not ench_off(i, e):
			n += Data.CARDS[e[0]].get("amt", 1)
	return n


## How many of player i's enchantments have effect fx (Feedback and Manabarbs stack).
func count_enchantment(i: int, fx: int) -> int:
	var n := 0
	for e in s["players"][i]["ench"]:
		if Data.CARDS[e[0]]["fx"] == fx and not ench_off(i, e):
			n += 1
	return n


func _enchant(p: Dictionary, id: int, extra := -1) -> void:
	var cd: Dictionary = Data.CARDS[id]
	if cd.has("dur"):
		extra = cd["dur"]  # Hits left before the weapon breaks.
	if cd.get("elf_scaling", 0):
		p["silver"] = 0  # A fresh Silver Sword starts at +0.
	if cd.get("elf_mail", 0):
		p["silver_mail"] = 0  # A fresh Silver Mail starts at 0.
	if cd.get("dshield", false):
		p["dshield"] = true
	var slot := -1
	if not Data.is_equipment(id):
		slot = _podium_for(p, cd["c"], id)
	var e := [id, 0, extra, slot]
	if cd["fx"] == Data.FX_PROSPERITY:
		# +v maximum (and mana) of its colour, up to the cap; e[4] remembers how much it really
		# added, which comes off again when it goes.
		var k := line_of(p, cd["c"])
		var add := 0
		if k >= 0:
			add = mini(cd["v"], line_cap(p) - p["max_mana"][k])
			p["max_mana"][k] += add
			p["mana"][k] = mini(p["mana"][k] + add, p["max_mana"][k])
		e.append(add)
	elif cd["fx"] == Data.FX_ELF_TRANQ:
		e.append(_seal(1 - s["players"].find(p)))
	elif cd["fx"] == Data.FX_SEAS:
		e.append_array(_seas_take(1 - s["players"].find(p), count_enchantment(s["players"].find(p), Data.FX_SEAS)))
	p["ench"].append(e)


## Spreading Seas lands: player o's newest crystal that isn't blue and isn't taken by an earlier Seas
## (`taken` of ours are up: it goes back that many crystals, then on through their lines) turns blue: that line loses 1 maximum (and any mana above it),
## and their blue line, if they play blue, gains it. Returns [line it came from or -1, 1 if the blue
## line gained it], kept on the enchantment entry so it can be undone.
func _seas_take(o: int, taken: int) -> Array:
	var q: Dictionary = s["players"][o]
	var n: int = q["lines"].size()
	if n == 0:
		return [-1, 0]
	var start: int = (q["crystals"] - 1 - taken + n * 8) % n
	for k in n:
		var idx: int = (start - k + n) % n
		if q["lines"][idx] != Data.BLUE and q["max_mana"][idx] > 0:
			q["max_mana"][idx] -= 1
			q["mana"][idx] = mini(q["mana"][idx], q["max_mana"][idx])
			var gained := 0
			var bl := line_of(q, Data.BLUE)
			if bl >= 0 and q["max_mana"][bl] < line_cap(q):
				q["max_mana"][bl] += 1
				gained = 1
			_fx(q["x"], q["y"], FX_DRAIN, Data.BLUE)
			return [idx, gained]
	return [-1, 0]


## Elvish Tranquility lands: it takes up one of player o's podiums: a free one (any colour), else the
## one with their oldest enchantment, which is destroyed. Returns the podium (-1 if all are sealed).
func _seal(o: int) -> int:
	var q: Dictionary = s["players"][o]
	var pods := podiums(q)
	var k := -1
	for t in pods.size():
		if pods[t][1] == null and not pods[t][2]:
			k = t
			break
	if k < 0:
		var oldest: int = q["ench"].size()
		for t in pods.size():
			if pods[t][1] != null and q["ench"].find(pods[t][1]) < oldest:
				oldest = q["ench"].find(pods[t][1])
				k = t
		if k < 0:
			return -1
		_fx(q["x"], q["y"], FX_WAVE, Data.GREEN)
		_dispel(o, oldest)
	q["sealed"].append(k)
	return k


## Which of p's podiums a new enchantment of colour c goes on. A free podium of its colour (the
## first); with none free, the one holding the oldest enchantment of that colour, which is taken
## down for it. Colourless (Winds of Fate) enchantments take a random free podium of any colour,
## or with none free replace a random one. -1 if there's no podium for it at all.
func _podium_for(p: Dictionary, c: int, id := -1) -> int:
	var i: int = s["players"].find(p)
	var pods := podiums(p)
	var free := []
	var taken := []
	for k in pods.size():
		# A gold enchantment (Glare of Subdual) fits a podium of any of its colours.
		var fits: bool = pods[k][0] == c or (id >= 0 and pods[k][0] in Data.card_colors(id))
		if (not fits and c != Data.COLORLESS) or pods[k][2]:
			continue
		(free if pods[k][1] == null else taken).append(k)
	if not free.is_empty():
		return free[FMath.hash2(s["frame"], 8080 + i) % free.size()] if c == Data.COLORLESS else free[0]
	if taken.is_empty():
		return -1
	var k: int = taken[FMath.hash2(s["frame"], 8181 + i) % taken.size()]
	if c != Data.COLORLESS:
		# The oldest enchantment on one of this colour's podiums comes down: the oldest that isn't
		# another copy of the card being cast (or the oldest of all, if they're all copies).
		var others := taken.filter(func(t): return pods[t][1][0] != id)
		var pool: Array = others if not others.is_empty() else taken
		var oldest: int = p["ench"].size()
		for t in pool:
			oldest = mini(oldest, p["ench"].find(pods[t][1]))
		k = pool[0]
		for t in pool:
			if p["ench"].find(pods[t][1]) == oldest:
				k = t
	var j: int = p["ench"].find(pods[k][1])
	if j >= 0:
		_fx(p["x"], p["y"], FX_WAVE, Data.CARDS[pods[k][1][0]]["c"])
		_dispel(i, j)
	return k


## Deathrattle (a trigger type): creature c has died; what its card does now.
func _deathrattle(c: Dictionary) -> void:
	var cd: Dictionary = Data.CARDS[c["card"]]
	var owner_p: Dictionary = s["players"][c["town"] if c.get("town", -1) >= 0 else c["own"]]
	match cd["fx"]:
		Data.FX_RHINO:
			# Siege Rhino: its owner gains v life.
			if owner_p["st"] != ST_DEAD:
				_gain_life(owner_p, cd["v"])
				_fx(owner_p["x"], owner_p["y"], FX_HEAL, Data.WHITE)
		Data.FX_DEATH_FLAME:
			# Goblin Arsonist: an Engulfing Flame from where it fell.
			_engulf(c["own"], c["x"], c["y"], cd["v"] + ember(), Data.T_ENEMY | Data.T_CLOSEST)
		Data.FX_DEATH_SHRINK:
			# Death's-Head Buzzard / Havoc Demon: every creature -v/-v until it respawns; any left with
			# no toughness dies.
			var v: int = cd["v"]
			_fx(c["x"], c["y"], FX_WAVE, Data.BLACK)
			for o in s["cr"].duplicate():
				if _alive(o):
					o["tbuff"] = o.get("tbuff", 0) - v
					if o["dmg"] >= _toughness(o):
						_kill_creature(o, -1)


## Deathrattle on an enchantment: player i's card id has been destroyed (dispelled, replaced...).
func _ench_deathrattle(i: int, p: Dictionary, id: int) -> void:
	match Data.CARDS[id]["fx"]:
		Data.FX_DWARF_PODIUM:
			# Dwarven Podium: life for each Dwarf its owner controls.
			if p["st"] == ST_DEAD:
				return
			var dwarves := 0
			for c in s["cr"]:
				if c["own"] == i and _alive(c) and Data.has_type(c["card"], "Dwarf"):
					dwarves += 1
			if dwarves > 0:
				_gain_life(p, dwarves)
				_fx(p["x"], p["y"], FX_HEAL, Data.GREEN)


## Removes player i's enchantment number j. A dispelled Control Magic gives its creature back.
func _dispel(i: int, j: int) -> void:
	var p: Dictionary = s["players"][i]
	var e: Array = p["ench"][j]
	p["ench"].remove_at(j)
	p["graveyard"].append(e[0])
	if Data.CARDS[e[0]]["fx"] == Data.FX_PROSPERITY and e.size() > 4:
		var k := line_of(p, Data.CARDS[e[0]]["c"])
		if k >= 0:
			p["max_mana"][k] -= e[4]
			p["mana"][k] = mini(p["mana"][k], p["max_mana"][k])
	if Data.CARDS[e[0]].get("deathrattle", false):
		_ench_deathrattle(i, p, e[0])
	if Data.CARDS[e[0]]["fx"] == Data.FX_SEAS and e.size() > 5 and e[4] >= 0:
		# Spreading Seas goes: the crystal it turned blue is its old colour again.
		var q: Dictionary = s["players"][1 - i]
		if e[4] < q["max_mana"].size():
			q["max_mana"][e[4]] = mini(q["max_mana"][e[4]] + 1, line_cap(q))
		if e[5]:
			var bl := line_of(q, Data.BLUE)
			if bl >= 0:
				q["max_mana"][bl] = maxi(q["max_mana"][bl] - 1, 0)
				q["mana"][bl] = mini(q["mana"][bl], q["max_mana"][bl])
	if Data.CARDS[e[0]]["fx"] == Data.FX_ELF_TRANQ and e.size() > 4 and e[4] >= 0:
		s["players"][1 - i]["sealed"].erase(e[4])  # The enemy's podium is free again.
	if Data.CARDS[e[0]]["fx"] == Data.FX_CONTROL:
		var c := find_creature(e[2])
		if not c.is_empty() and c["own"] == i and c["st"] != CR_DEAD:
			c["own"] = 1 - i
			c["px"] = Data.ARENA_W * ONE - c["px"]
			c["tgt"] = -1
			_vanish(c)


# --- Casting ---

## The card in slot `slot` of category `cat`, or -1.
static func book_card(p: Dictionary, cat: int, slot: int) -> int:
	var q: Array = p["winds"] if cat == MENU_WINDS else p["book"][cat]
	return q[slot] if slot < q.size() else -1


## What slot `slot` of category `cat` casts for player i right now: the book's card, or, while
## that card is a legendary creature on the board, its other spell. -1 if the slot is empty.
func slot_card(i: int, cat: int, slot: int) -> int:
	var id := book_card(s["players"][i], cat, slot)
	if cat == MENU_WINDS and id >= 0 and s["players"][i].get("warden_lock", false):
		# The Avatar was summoned: the Winds offer only its Warden until one dies.
		return Data.card_id_any(Data.SEASON_WARDENS[s["players"][i]["season"]])
	if id >= 0 and Data.CARDS[id].has("breaks_id") and id in s["players"][i].get("broke", []):
		return Data.CARDS[id]["breaks_id"]  # It broke: the slot casts what it broke into.
	if id >= 0 and Data.CARDS[id].get("legend", false) and Data.CARDS[id].has("alt") and (_legend_in_play(i, id) or legend_spent(i, id)):
		# A legendary in play, or played already this game (unless elusive): its other card.
		return Data.CARDS[id]["alt"]
	if id >= 0 and Data.CARDS[id]["n"] == Data.MULTANI_CYCLE[0]:
		# Multani's slot: whichever of his shields is next in the cycle.
		return Data.card_id_any(Data.MULTANI_CYCLE[s["players"][i].get("multani_k", 0)])
	if id >= 0 and Data.CARDS[id].has("flip_id") and id in s["players"][i].get("flipped", []):
		return Data.CARDS[id]["flip_id"]  # A flip card on its other side (Dwarvish Remembrance).
	if id >= 0 and Data.CARDS[id].get("grudge_cycle", false):
		return _grudge_slot(i, id)
	if id >= 0 and Data.CARDS[id]["fx"] == Data.FX_ELF_AVATAR:
		return _avatar_slot(i, id)
	if id >= 0 and Data.CARDS[id].has("king_id") and _has_card_in_play(i, id) and not _legend_anywhere(Data.CARDS[id]["king_id"]):
		# Elvish Prosperity: with one on a podium (and no King on the board) the slot casts the King.
		return Data.CARDS[id]["king_id"]
	return id


## Deals one of the Avatar's shards not cast yet, at random, into her slot (-1 once all are cast).
func _deal_shard(i: int, p: Dictionary) -> void:
	var left := []
	var av: int = p.get("eav_av", -1)
	for n in (Data.CARDS[av].get("shards", Data.AVATAR_SHARDS) if av >= 0 else Data.AVATAR_SHARDS):
		var sid := Data.card_id_any(n)
		if sid >= 0 and not sid in p["eav_cast"]:
			left.append(sid)
	p["eav_next"] = left[FMath.hash2(s["frame"], 5150 + i) % left.size()] if not left.is_empty() else -1


## High King of Grudges' slot: a random Memory not cast yet (the same one until it's cast: it hangs
## on how many are cast); after all four, the High King; once he's died, blank until High King of
## Memory's deathrattle gives him back.
func _grudge_slot(i: int, id: int) -> int:
	var p: Dictionary = s["players"][i]
	var cast: Array = p.get("gr_cast", [])
	var left := []
	for n in Data.CARDS[id].get("shards", []):
		var mid := Data.card_id_any(str(n))
		if mid >= 0 and not mid in cast:
			left.append(mid)
	if not left.is_empty():
		return left[FMath.hash2(int(s["duels"]) * 97 + cast.size() + int(p.get("gr_loops", 0)) * 13, 7171 + i) % left.size()]
	return Data.card_id_any(str(Data.CARDS[id].get("blank", "")))  # The High King is out (he came on his own): blank.


## High King of Memory's deathrattle (the user's loop, 2026-11-27): everything starts over from the Book
## of Tranquility. The Book is whole and castable again, the High Kings leave the enchantment page
## (and can be cast again once it breaks again), and the Pact's slot is the Pact again.
func _tranquility_again(p: Dictionary) -> void:
	var pg: Array = p["book"][Data.ENCHANTMENT]
	for bid in pg.duplicate():
		var kings: Array = Data.CARDS[bid].get("breaks_book", [])
		if kings.is_empty():
			continue
		p["broke"].erase(bid)
		p["legends"].erase(bid)
		for kn in kings:
			var kid := Data.card_id_any(str(kn))
			pg.erase(kid)
			p["legends"].erase(kid)
			p["broke"].erase(kid)
	p["hk_dead"] = []


## Player p's High King of Grudges (the book card with the Grudges cycle), or -1.
static func _grudge_king(p: Dictionary) -> int:
	for cat in 3:
		for bid in p["book"][cat]:
			if Data.CARDS[bid].get("grudge_cycle", false):
				return bid
	return -1


## High King of Grudges comes into play for player i, free (after his last Memory, or back from High
## King of Memory's deathrattle). Not if he's already out.
func _grudges_come(i: int, p: Dictionary, gk: int) -> void:
	if _legend_anywhere(gk):
		return
	p["gr_out"] = true
	var up: bool = p.get("cast_up", false)
	var cx: int = p.get("cast_x", 0)
	p["cast_up"] = false
	p["cast_x"] = 0
	_resolve(i, p, gk)
	p["cast_up"] = up
	p["cast_x"] = cx


## What the Avatar of Elves' slot casts: her; after she's cast, Elvish Memory; once she has died,
## while a Memory lives, the shard that Memory dealt (until it's cast).
func _avatar_slot(i: int, id: int) -> int:
	var p: Dictionary = s["players"][i]
	if p.get("eav", 0) == 0:
		return id
	if p["eav"] == 2:
		return Data.card_id_any(str(Data.CARDS[id].get("reconstituted", "Avatar Reconstituted")))
	var memory := Data.card_id_any(str(Data.CARDS[id].get("memory", "Elvish Memory")))
	if p["eav_next"] >= 0 and p["eav_died"] and _legend_in_play(i, memory):
		return p["eav_next"]
	return memory


## True if player i has enchantment card id in play.
func _has_card_in_play(i: int, id: int) -> bool:
	for e in s["players"][i]["ench"]:
		if e[0] == id:
			return true
	return false


## A Winds of Fate card's season cast: for a player with a season, the card comes out as that
## season's Avatar when they have its cost in mana (any colours). Otherwise the card itself.
func season_form(i: int, id: int) -> int:
	var p: Dictionary = s["players"][i]
	var season: int = p.get("season", 0)
	if not Data.CARDS[id].get("winds", false) or p.get("warden_lock", false) or Data.SEASON_AVATARS[season] == "":
		return id
	var avatar := Data.card_id_any(Data.SEASON_AVATARS[season])
	if avatar < 0 or total_mana(p) < Data.CARDS[avatar]["cost"] + _cost_mod(i, avatar):
		return id
	return avatar


## The mana line that pays for card cd: its colour's, or for a red-or-green ("hybrid") card the
## fullest of its colours' lines; -1 if p has none of them.
static func pay_line(p: Dictionary, cd: Dictionary) -> int:
	if not cd.has("hybrid"):
		return line_of(p, cd["c"])
	var best := -1
	for c in cd["hybrid"]:
		var k := line_of(p, c)
		if k >= 0 and (best < 0 or p["mana"][k] > p["mana"][best]):
			best = k
	return best


## The mana p has to pay for card cd: its line's, or for a red-or-green ("hybrid") card all of its
## colours' lines together (any mix pays: 3 green + 2 black for a 5).
static func hybrid_mana(p: Dictionary, cd: Dictionary) -> int:
	if not cd.has("hybrid"):
		var line := line_of(p, cd["c"])
		return p["mana"][line] if line >= 0 else 0
	var n := 0
	for c in cd["hybrid"]:
		var k := line_of(p, c)
		if k >= 0:
			n += p["mana"][k]
	return n


## Pays n of a hybrid card cd's cost one mana at a time, each from the fullest of its colours'
## lines (on a tie the later colour of the card's pair), so what's left stays as even as it can:
## 4 red + 2 green paying 5 leaves 1 red.
static func pay_hybrid(p: Dictionary, cd: Dictionary, n: int) -> void:
	for step in n:
		var best := -1
		for c in cd["hybrid"]:
			var k := line_of(p, c)
			if k >= 0 and p["mana"][k] > 0 and (best < 0 or p["mana"][k] >= p["mana"][best]):
				best = k
		if best < 0:
			return
		p["mana"][best] -= 1


## A two-way card whose bigger form is gold (Thrash / Threat): the gold form when p can pay all of
## it, else the smaller one. Any other card: itself.
func _gold_form(i: int, id: int) -> int:
	var forms: Array = Data.CARDS[id].get("forms", [])
	if forms.size() < 2 or not Data.CARDS[forms[-1]].has("pay"):
		return id
	var p: Dictionary = s["players"][i]
	for pc in Data.CARDS[forms[-1]]["pay"]:
		var k := line_of(p, pc[0])
		if k < 0 or p["mana"][k] < pc[1]:
			return forms[0]
	return forms[-1]


## The form card id comes out as for player i with `mana`: the biggest affordable one (see
## Data.cast_form), skipping a legendary ("unique") form while one of theirs is already in play.
func _form(i: int, id: int, mana: int) -> int:
	var low: int = Data.CARDS[id].get("low_form_id", -1)
	if low >= 0 and Data.cast_form(id, mana) < 0:
		# Below its own forms: the low form, but only at its cheaper "behind" price (Element of Honor).
		return low if _cost_mod(i, low) < 0 and mana >= cost_of(i, low) else -1
	var f := Data.cast_form(id, mana)
	var blocked: bool = f >= 0 and (_seized(i, f) or (Data.CARDS[f].get("unique", false) and (_legend_anywhere(f) or legend_spent(i, f))))
	if not blocked:
		return f
	# Another form instead: legendary in play / spent, or Thoughtseize locked this one.
	var best := -1
	for g in Data.CARDS[id].get("forms", []):
		if g != f and mana >= Data.CARDS[g]["cost"] and not _seized(i, g):
			best = g
	return best


## What a multi-spell would come out as for player i right now (the biggest form their mana affords,
## legendary rules included), or its cheapest form when none is affordable yet. Other cards: themselves.
func shown_form(i: int, id: int) -> int:
	var cd: Dictionary = Data.CARDS[id]
	if not cd.has("forms") or cd["forms"].is_empty():
		return id
	if _gold_form(i, id) != id:
		return _gold_form(i, id)
	var p: Dictionary = s["players"][i]
	var mana: int = hybrid_mana(p, cd) - _cost_mod(i, id)
	var f := _form(i, id, mana)
	return f if f >= 0 else cd["forms"][0]


## True if player i has played legendary card id this game and it isn't elusive (so it's spent).
func legend_spent(i: int, id: int) -> bool:
	return not Data.CARDS[id].get("elusive", false) and id in s["players"][i].get("legends", [])


## True if legendary card id is on the board on either side (never two at once).
func _legend_anywhere(id: int) -> bool:
	return _legend_in_play(0, id) or _legend_in_play(1, id)


func _legend_in_play(i: int, id: int) -> bool:
	for c in s["cr"]:
		if c["card"] == id and c["own"] == i and (c["st"] != CR_DEAD or _will_return(c)):
			return true
	return false


func can_cast(i: int, cat: int, slot: int) -> bool:
	var p: Dictionary = s["players"][i]
	var id := slot_card(i, cat, slot)
	if id < 0:
		return false
	var cd: Dictionary = Data.CARDS[id]
	if cd.get("legend", false) and not cd.has("alt") and legend_spent(i, id):
		return false  # A once-a-game legendary with no other side (the Dwarven Artifact): spent.
	if cd.get("placeholder", false):
		return false  # A slot still to be designed (the broken Book of Tranquility).
	if feat_line(p) >= 0 and int(p["feat"][3]) <= 0:
		return false  # Irencrag Feat: its one spell is spent until the 5 s are up.
	if Data.is_charge(id, s["mode"]):
		var cl := line_of(p, cd["c"])
		return cl >= 0 and p["mana"][cl] >= Data.charge_start(id)  # A charge spell: 3 to start (Missile 4).
	id = _gold_form(i, id)  # Thrash / Threat: which side comes out.
	cd = Data.CARDS[id]
	var tax := _cost_mod(i, id)
	if cd.has("pay"):
		# Gold: enough of each colour.
		for pc in cd["pay"]:
			var gl := line_of(p, pc[0])
			if gl < 0 or p["mana"][gl] < pc[1]:
				return false
	elif cd["c"] == Data.COLORLESS:
		if total_mana(p) < cd["cost"] + tax:
			return false
		# A season's second cast: the Avatar, with enough mana.
		id = season_form(i, id)
		cd = Data.CARDS[id]
	else:
		var line := pay_line(p, cd)
		var have := hybrid_mana(p, cd)  # (A red-or-green card: both lines together.)
		if line < 0 or _form(i, id, have - tax) < 0:
			return false
		# A multi-spell: everything below is about the form it would come out as.
		id = _form(i, id, have - tax)
		cd = Data.CARDS[id]
	if _seized(i, id):
		return false  # Thoughtseize (the enemy's): this card is locked.
	if cd["k"] == Data.CREATURE:
		if (cd.get("unique", false) or cd.get("legend", false)) and (_legend_anywhere(id) or legend_spent(i, id)):
			return false  # Legendary: never two on the board (either side), once a game unless elusive.
		if s["mode"] == Data.MODE_SOUTH_PLUS and copies_out(i, id) >= SOUTH_PLUS_COPIES:
			return false  # Plus South+: no more than 2 of one creature at once.
		return creatures_toward_cap(i) < max_creatures()
	if cd["k"] == Data.ENCHANTMENT and not Data.is_equipment(id) and _reconstituted_out():
		return false  # Avatar Reconstituted: no enchantments while it's in play.
	if cd["fx"] == Data.FX_ARTIFACT and p["ench"].any(func(e): return e[0] == id):
		return false  # Duelyst artifacts: only one of each at a time (cast it again once it breaks).
	match cd["fx"]:
		Data.FX_DISENCHANT:
			return _newest_non_artifact(s["players"][1 - i]) >= 0
		Data.FX_SERENITY:
			return not podium_enchantments(s["players"][1 - i]).is_empty()
		Data.FX_CONSUMPTION:
			return s["players"][1 - i]["ench"].any(func(e): return not Data.is_equipment(e[0]))
		Data.FX_GOLGARI_DOMINANCE:
			return _count_creatures(i) > 0
		Data.FX_DRAGONSTORM:
			return _best_dragon(p) >= 0 and creatures_toward_cap(i) < max_creatures()
		Data.FX_COUNTER, Data.FX_SPELLJACK:
			return s["players"][1 - i]["cast"] >= 0 and counterable(s["players"][1 - i]["cast"], id)
		Data.FX_GUILE:
			return _count_creatures(i) > 0
		Data.FX_CLONE:
			return _any_creatures() and creatures_toward_cap(i) < max_creatures()
		Data.FX_RUN_WILD, Data.FX_GUIDED, Data.FX_SPIRITUALIZE, Data.FX_PUMP:
			return not _nearest_creature(p["x"], p["y"], i, 1 << 40, true, -1, false, false, _would_key(p, id)).is_empty()
		Data.FX_OVERRUN, Data.FX_HONOR:
			var wk := _would_key(p, id)
			return s["cr"].any(func(c): return c["own"] == i and _alive(c) and not has_spell(c, wk))
		Data.FX_FOCUS:
			return _count_creatures(i) > 0
		Data.FX_SPELL:
			return cd["eff"] in ["mana", "protect"] or not targets(i, p["x"], p["y"], cd["aim"]).is_empty()
		Data.FX_DUELYST_SPELL:
			return _duelyst_spell_ok(i, p, cd)
		Data.FX_TRANQUILITY:
			return _enchantments_in_play() > 0
		Data.FX_FLAME, Data.FX_FORCE_RESPAWN:
			return not targets(i, p["x"], p["y"], cd["aim"]).is_empty()
		Data.FX_BOLT:
			return not targets(i, p["x"], p["y"], cd.get("aim", Data.T_ENEMY | Data.T_CLOSEST)).is_empty()
		Data.FX_CRYSTAL_BREAK:
			return not s["players"][1 - i]["crystal"].is_empty()
		Data.FX_EXILE, Data.FX_BOUNCE:
			return not _nearest_creature(p["x"], p["y"], 1 - i, 1 << 40, true, -1, false, true).is_empty()
		Data.FX_CONTROL:
			return not _nearest_creature(p["x"], p["y"], 1 - i, 1 << 40, true, -1, false, true).is_empty() and creatures_toward_cap(i) < max_creatures()
		Data.FX_TERROR:
			return not _nearest_creature(p["x"], p["y"], 1 - i, 1 << 40, true, Data.BLACK, false, true).is_empty()
		Data.FX_STONEGLARE:
			return not _nearest_creature(p["x"], p["y"], 1 - i, 1 << 40, true, -1, false, true).is_empty()
		Data.FX_THRASH:
			return _count_creatures(i) > 0 and not targets(i, p["x"], p["y"], Data.T_ENEMY | Data.T_FARTHEST).is_empty()
		Data.FX_TOKEN:
			return true  # A token never counts toward the creature limit.
		Data.FX_GROWTH, Data.FX_RECKLESS:
			return not _nearest_creature(p["x"], p["y"], i, 1 << 40, true, -1, false, false, _would_key(p, id)).is_empty()
		Data.FX_THREATEN, Data.FX_INSURRECTION:
			return not _nearest_creature(p["x"], p["y"], 1 - i, 1 << 40, true, -1, false, true).is_empty()
	return true


func _start_cast(i: int, p: Dictionary, cat: int, slot: int, want: int) -> void:
	var id := slot_card(i, cat, slot)
	if cat != MENU_WINDS and not book_card(p, cat, slot) in p["played"]:
		p["played"].append(book_card(p, cat, slot))  # The Dwarven Artifact counts the ones not cast yet.
	if cat != MENU_WINDS:
		# Multani's Arm (either side's): this book card comes off its list.
		for pl in s["players"]:
			pl["arm_left"].erase([i, book_card(p, cat, slot)])
	var cd: Dictionary = Data.CARDS[id]
	if cd["c"] == Data.COLORLESS:
		id = season_form(i, id)  # A season's Avatar, with enough mana.
		cd = Data.CARDS[id]
	id = _gold_form(i, id)  # Thrash / Threat: which side comes out.
	cd = Data.CARDS[id]
	var tax := _cost_mod(i, id)  # A sorcery tax, or a cheaper "behind" price.
	var paid: int
	if cd.has("pay"):
		# Gold: each colour's share from its own line.
		p["cast_up"] = false
		p["cast_maxed"] = false
		paid = cd["cost"]
		for pc in cd["pay"]:
			p["mana"][line_of(p, pc[0])] -= pc[1]
		p["cast_x"] = paid
	elif cd["c"] == Data.COLORLESS:
		# Colourless: paid a mana at a time from the fullest line.
		p["cast_up"] = false
		paid = cd["cost"] + tax
		for n in paid:
			_drain_one_mana(p)
	else:
		var line := pay_line(p, cd)
		var have := hybrid_mana(p, cd)  # (A red-or-green card: both lines together.)
		# A multi-spell comes out as the biggest form the mana affords.
		id = _form(i, id, have - tax)
		cd = Data.CARDS[id]
		tax = _cost_mod(i, id)  # The form's own price (Element of Honor's behind price).
		have = hybrid_mana(p, cd)
		# Empowered cast: with enough mana the same card comes out as its bigger version.
		p["cast_up"] = cd.has("up_cost") and have >= cd["up_cost"]
		paid = (cd["up_cost"] if p["cast_up"] else cd["cost"]) + tax
		p["cast_maxed"] = wild_maxed(i, id)
		if cd.get("x_cost", false) or p["cast_maxed"]:
			paid = have  # All of it (Forbidden Focus, overgrown Wild Growth): X is what's left after any tax.
		p["cast_x"] = paid - tax
		if cd["fx"] == Data.FX_ETERNAL:
			# Eternal Dragon: the dragon's full price if the line has it (7, or 5 once one has
			# died: cast_x 1), else the 2 for the crystals (cast_x 0).
			var big: int = cd["big_after"] if p.get("eternal_died", false) else cd["big"]
			p["cast_x"] = 1 if p["mana"][line] >= big + tax else 0
			if p["cast_x"] == 1:
				paid = big + tax
		if cd.has("hybrid"):
			pay_hybrid(p, cd, paid)  # Any mix of its colours, fullest first.
		else:
			p["mana"][line] -= paid
	var ch: Array = p.get("charge", [])
	if not ch.is_empty() and Data.is_charge(id, s["mode"]):
		# A charge spell: X instead of its price (the normal price was taken above: give it back).
		var cl := line_of(p, cd["c"])
		p["mana"][cl] += paid - int(ch[3])
		paid = int(ch[3])
		p["cast_x"] = paid
		p["cast_up"] = false
	p["cast_paid"] = paid
	p["last_cast"] = id
	p.erase("tax_next_%d" % int(cd["k"]))  # (A Grudge's tax is paid: gone.)
	if cd["k"] == Data.CREATURE:
		if not p.has("cast_types") or cd.get("giant", false):
			p["cast_types"] = []  # (A Giant cast: the count starts again, with its own type: 11 next.)
		for ty in cd.get("types", []):
			if ty == "Shapeshifter":
				p["cast_types"].append("Shapeshifter%d" % p["cast_types"].size())  # Always a new type.
			elif not ty in p["cast_types"]:
				p["cast_types"].append(ty)  # The creature types cast this duel (the Giants).
	# Runic creatures (the user's word, 2026-11-27): creatures cast from the enchantment page.
	p["cast_runic"] = cat == Data.ENCHANTMENT and cd["k"] == Data.CREATURE
	if feat_line(p) >= 0:
		p["feat"][3] = int(p["feat"][3]) - 1  # Irencrag Feat: the one spell.
	p["cast_en"] = 0
	if cat != MENU_WINDS:
		var bk := book_card(p, cat, slot)
		var en: Array = p.get("enabled", [])
		if bk in en:
			en.erase(bk)  # Enabled: this cast uses one up.
			p["cast_en"] = 1
	# Storm: one more copy for each spell cast in the last STORM_FRAMES, counted as it's cast.
	var recent: Array = p["cast_log"].filter(func(fr): return s["frame"] - fr <= Data.STORM_FRAMES)
	p["storm"] = mini(recent.size(), int(cd.get("storm", 0))) if cd.has("storm") else 0
	recent.append(s["frame"])
	p["cast_log"] = recent
	p["cast"] = id
	p["cast_t"] = 0
	p["cast_len"] = Data.cast_frames(id, paid, s["mode"], s.get("timed_cast", false))
	if not ch.is_empty() and Data.is_charge(id, s["mode"]):
		p["cast_len"] = Data.CHARGE_CAST  # Let go: it goes off almost at once.
	p["face"] = want
	_fx(p["x"], p["y"], FX_CAST, cd["c"])
	# Scab-Clan Berserker (either side's): a non-creature spell costs its caster v.
	if cd["k"] != Data.CREATURE:
		for c in s["cr"]:
			if _alive(c) and Data.CARDS[c["card"]]["fx"] == Data.FX_SCAB:
				_fx(c["x"], c["y"], FX_BURN, Data.RED)
				hurt_wizard(i, Data.CARDS[c["card"]]["v"], c["x"], c["y"], false, true)
	# Feedback / Manabarbs on the other side: casting hurts.
	var pain := 0
	for e in s["players"][1 - i]["ench"]:
		if Data.CARDS[e[0]]["fx"] == Data.FX_CAST_PAIN and not ench_off(1 - i, e):
			pain += Data.CARDS[e[0]]["v"]
	if pain > 0:
		_lose_life(p, pain)
		_fx(p["x"], p["y"], FX_BURN, -1)


func _resolve(i: int, p: Dictionary, id: int) -> void:
	if id < 0:
		return
	var cd: Dictionary = Data.CARDS[id]
	for v in s["cr"]:
		var vn: int = Data.CARDS[v["card"]].get("vindicator", 0)
		if vn > 0 and v["own"] != i and _alive(v):
			v["pp"] = v.get("pp", 0) + vn  # Vindicator: the opponent cast something.
			v["pt"] = v.get("pt", 0) + vn
			_fx(v["x"], v["y"], FX_HEAL, Data.CARDS[v["card"]]["c"])
	if cd["k"] == Data.CREATURE:
		s["cr_cast"] = int(s.get("cr_cast", 0)) + 1  # Creatures cast so far (Mandrake).
		if cd.get("mandrake", 0) > 0:
			p["mandrake_at"] = s["cr_cast"]  # Back to full price.
	if cd["k"] == Data.SORCERY and cd.get("duelyst", false):
		_use_next(p, "vortex")  # Mana Vortex: used up.
		if _aura_count(i, "seraph") > 0 and s["frame"] - int(p.get("seraph_at", -99999)) >= Data.WIZ_TURN:
			p["seraph_at"] = s["frame"]  # Ghost Seraphim's discount used for this 8 s.
		var recent: Array = p.get("spell_frames", []).filter(func(fr): return s["frame"] - fr < Data.WIZ_TURN)
		recent.append(s["frame"])
		p["spell_frames"] = recent  # Sorceries cast lately (Firestorm Mantra).
	if cd["k"] != Data.CREATURE:
		for v in s["cr"]:
			var bn: int = Data.CARDS[v["card"]].get("basilysk", 0)
			if bn > 0 and v["own"] != i and _alive(v):
				v["pp"] = v.get("pp", 0) + bn  # Moonlit Basilysk: the opponent cast a spell.
				v["pt"] = v.get("pt", 0) + bn
		for v in s["cr"]:
			if _alive(v) and Data.CARDS[v["card"]].get("visionar", 0) > 0:
				v["pp"] = v.get("pp", 0) + 1  # Visionar: a non-creature card was cast (either side).
				v["pt"] = v.get("pt", 0) + 1
				_fx(v["x"], v["y"], FX_HEAL, Data.CARDS[v["card"]]["c"])
	if cd["k"] == Data.SORCERY:
		_cur_spell = id
		for o in s["cr"].duplicate():
			if o["own"] != i and _alive(o) and Data.CARDS[o["card"]].has("on_enemy_spell"):
				_duelyst_effects(o["own"], o, Data.CARDS[o["card"]]["on_enemy_spell"])  # Mind-Cage Oni, Xerroloth.
		_sentinel_check(1 - i, "spell", {})  # The enemy's "Spell cast" Sentinels.
		_cur_spell = -1
		_artifact_effects(i, "on_spell")  # Bloodrage Mask.
		_creature_triggers(i, "on_spell")  # Catalyst Quillbeast.
	if cd["k"] != Data.CREATURE:
		p["spells"] += 1  # A sorcery or enchantment went off.
	if cd["k"] != Data.CREATURE and cd.get("legend", false) and not id in p["legends"]:
		p["legends"].append(id)  # A legendary spell or item (the Dwarven Artifact): once a game.
	if cd.has("flip_id"):
		p["flipped"].append(id)  # Its slot flips to the other side.
	for f in p.get("flipped", []).duplicate():
		if Data.CARDS[f]["flip_id"] == id:
			p["flipped"].erase(f)  # The other side was cast: the slot flips back.
	var mk: int = Data.MULTANI_CYCLE.find(cd["n"])
	if mk >= 0:
		p["multani_k"] = (mk + 1) % Data.MULTANI_CYCLE.size()  # The slot moves on to the next shield.
		p["multani_cast"] = true
	elif cd["k"] == Data.CREATURE and not p.get("multani_cast", false):
		# Until a Multani shield is first cast, each creature summoned turns his slot on by one.
		p["multani_k"] = (p.get("multani_k", 0) + 1) % Data.MULTANI_CYCLE.size()
	if cd.get("arm", 0):
		# Multani's Arm: note every card in both spell books (not the Winds) afresh.
		p["arm_left"] = []
		for k in 2:
			for cat in 3:
				for b in s["players"][k]["book"][cat]:
					p["arm_left"].append([k, b])
	if cd["fx"] == Data.FX_WILD_GROWTH and p.get("cast_maxed", false):
		p["cast_maxed"] = false
		_wild_summon(i, p, p.get("cast_x", 0))
		return
	if cd["fx"] == Data.FX_ELF_AVATAR:
		# The cycle starts over: her slot casts Elvish Memory now.
		p["eav"] = 1
		p["eav_av"] = id  # (Which Avatar: of Elves, or of Dwarves.)
		p["eav_died"] = false
		p["eav_cast"] = []
		p["eav_next"] = -1
	elif cd["fx"] == Data.FX_ELF_MEMORY:
		_deal_shard(i, p)
	elif cd.get("grudge_memory", false):
		# One of High King of Grudges' Memories: cast once; the slot turns to the next.
		if not p.has("gr_cast"):
			p["gr_cast"] = []
		p["gr_cast"].append(id)
		p["grudge_next"] = int(p.get("grudge_next", 0)) + int(cd.get("grudge_next", 0))  # Body Grudge.
		if cd.has("next_tax"):
			# Despair / Hate Grudge: the enemy's next sorcery / creature costs more.
			var key := "tax_next_%d" % int(cd["next_tax"][0])
			var foe: Dictionary = s["players"][1 - i]
			foe[key] = int(foe.get(key, 0)) + int(cd["next_tax"][1])
		var gk := _grudge_king(p)
		if gk >= 0 and p["gr_cast"].size() >= Data.CARDS[gk].get("shards", []).size():
			_grudges_come(i, p, gk)  # The last Memory: High King of Grudges comes into play, free.
	elif cd.get("avatar_shard", false):
		# Cast: it's gone for this cycle, and while the Memory lives the next one comes up.
		p["eav_cast"].append(id)
		_deal_shard(i, p)
	var o: Dictionary = s["players"][1 - i]
	if cd["k"] == Data.CREATURE:
		var d := 60 * ONE
		var x: int = p["x"] + FMath.cos_a(p["face"]) * d / TRIG
		var y: int = p["y"] + FMath.sin_a(p["face"]) * d / TRIG
		_spawn_creature(id, i, x, y, p["face"], p["y"])
		if p.get("cast_runic", false):
			s["cr"].back()["runic"] = true  # Cast from the enchantment page: a runic creature.
			p["cast_runic"] = false
		if Data.is_charge(id, s["mode"]):
			# Plus South+ charged creature (Magma Giant): X/X.
			var xc: int = maxi(int(p.get("cast_x", 0)), Data.charge_start(id))
			s["cr"].back()["p"] = xc
			s["cr"].back()["t"] = xc
			p["cast_x"] = 0
		if int(p.get("cast_en", 0)) > 0:
			p["cast_en"] = 0
			var en_c: Dictionary = s["cr"].back()
			en_c["pp"] = en_c.get("pp", 0) + Data.ENABLE_BONUS  # Enabled: +1/+1 for good.
			en_c["pt"] = en_c.get("pt", 0) + Data.ENABLE_BONUS
			_fx(en_c["x"], en_c["y"], FX_HEAL, Data.CARDS[id]["c"])
		if cd.get("duelyst", false):
			_duelyst_summoned(i, s["cr"].back())  # Opening Gambit, Bond, Rizen.
		if cd["fx"] == Data.FX_SPRING:
			_spring(i, p, s["cr"].back())
		elif cd.get("spring_avatar", false):
			_avatar_bolts(i, p, s["cr"].back())  # (Its counters came with the summon.)
		elif cd["fx"] == Data.FX_ELF_AVATAR:
			_elf_avatar(i, p, s["cr"].back())
		elif cd["fx"] == Data.FX_RECONSTITUTED:
			_reconstituted(i, p, s["cr"].back())
		elif cd["fx"] == Data.FX_RHINO:
			# Siege Rhino arrives: v damage to the enemy wizard.
			var ow: Dictionary = s["players"][1 - i]
			hurt_wizard(1 - i, cd["v"], ow["x"], ow["y"] - ONE, false, true)
		elif cd["fx"] == Data.FX_HIERARCH:
			_gain_life(p, cd["v"])  # Loxodon Hierarch.
			_fx(p["x"], p["y"], FX_HEAL, Data.WHITE)
		elif cd["fx"] == Data.FX_SOWER:
			_sower(i, p, s["cr"].back())
		elif cd["fx"] == Data.FX_REVENGE:
			_revenge(i, p, id)
		elif cd["fx"] == Data.FX_CASCADE:
			_cascade(i, p, cd["cost"], id)
		elif cd["fx"] == Data.FX_TITAN:
			_titan_crystals(s["cr"].back())
		elif cd["fx"] == Data.FX_INFERNO_TITAN:
			_inferno_titan(s["cr"].back())
		elif cd["fx"] == Data.FX_HELLKITE:
			_hellkite(i, s["cr"].back(), cd["v"])
		elif cd["fx"] == Data.FX_MONK:
			_gain_life(p, cd["v"])  # Venerable Monk.
			_fx(p["x"], p["y"], FX_HEAL, Data.WHITE)
		if Data.has_type(id, "Elf"):
			# Silver Sword / Mail: half an Elf's base power / toughness (rounded up) raises them.
			# (Elvish Obsession raises the base, so it counts here too.)
			var elf: Dictionary = s["cr"].back()
			var sword := item_of(p, Data.FX_WEAPON)
			if not sword.is_empty() and Data.CARDS[sword[0]].get("elf_scaling", 0):
				var pw: int = (cd["up_p"] if p["cast_up"] else elf["p"]) + _obsession(elf)
				p["silver"] = maxi(p.get("silver", 0), (pw + 1) / 2)
			var mail := item_of(p, Data.FX_ARMOR)
			if not mail.is_empty() and Data.CARDS[mail[0]].get("elf_mail", 0):
				var tg: int = (cd["up_t"] if p["cast_up"] else elf["t"]) + _obsession(elf)
				p["silver_mail"] = maxi(p.get("silver_mail", 0), (tg + 1) / 2)
		if (cd.get("unique", false) or cd.get("legend", false)) and not id in p["legends"]:
			p["legends"].append(id)
		if not id in p["summoned"]:
			p["summoned"].append(id)
		if cd["fx"] == Data.FX_SCOUT:
			# Subterranean Scout arrives: our closest other creature with v or less power becomes
			# unblockable until it respawns.
			var scout: Dictionary = s["cr"].back()
			var pick := {}
			var pick_d := 0
			for c in s["cr"]:
				if c == scout or c["own"] != i or not _alive(c) or _power(c) > cd["v"]:
					continue
				var d2 := FMath.dist2(scout["x"], scout["y"], c["x"], c["y"])
				if pick.is_empty() or d2 < pick_d:
					pick = c
					pick_d = d2
			if not pick.is_empty():
				pick["tkw"] = pick.get("tkw", 0) | Data.KW_UNBLOCKABLE
				pick["tgt"] = -1
				_fx(pick["x"], pick["y"], FX_WAVE, Data.RED)
		if cd["fx"] == Data.FX_ENTHRALL:
			# Enthralling Victor arrives: Threaten the closest enemy creature with v or less power.
			var best := {}
			var best_d := 0
			for c in s["cr"]:
				if c["own"] != 1 - i or not _alive(c) or has_kw(c, Data.KW_HEXPROOF) or _power(c) > cd["v"]:
					continue
				var d2 := FMath.dist2(x, y, c["x"], c["y"])
				if best.is_empty() or d2 < best_d:
					best = c
					best_d = d2
			if not best.is_empty():
				_threaten(best, i)
		if cd["fx"] == Data.FX_RENEGADE:
			# Ezuri / Invading King arrives: it rallies its tribe of ours, itself included.
			_rally(s["cr"].back())
		if cd["fx"] == Data.FX_REAVER:
			# Reaver Demon arrives: every non-black creature is destroyed (no regenerating).
			_fx(x, y, FX_WAVE, Data.BLACK)
			for c in s["cr"].duplicate():
				if _alive(c) and not color_is(c["card"], Data.BLACK, true):
					_fx(c["x"], c["y"], FX_DRAIN, Data.BLACK)
					_kill_creature(c, -1, false)
		if cd["fx"] == Data.FX_MAGMA:
			# Magma Giant arrives: v damage to every creature (itself too) and both wizards.
			_fx(x, y, FX_BOOM, Data.RED)
			for c in s["cr"].duplicate():
				if _alive(c):
					hurt_creature(c, cd["v"] + ember(), -1, i)
			for k in [1 - i, i]:
				var w: Dictionary = s["players"][k]
				# Plus South+: the enemy can guard it; its caster never can.
				var guardable: bool = s["mode"] == Data.MODE_SOUTH_PLUS and k != i
				# (From the Giant, so a guard facing it holds; its caster's hit has no direction to guard.)
				hurt_wizard(k, cd["v"] + ember(), x if guardable else w["x"], y if guardable else w["y"] - ONE, guardable, true)
		if p["cast_up"]:
			var c: Dictionary = s["cr"].back()
			c["p"] = cd["up_p"]
			c["t"] = cd["up_t"]
		return
	var v: int = cd["v"]
	if Data.is_charge(id, s["mode"]):
		v = maxi(int(p.get("cast_x", Data.charge_start(id))), Data.charge_start(id))  # A charge spell: X.
		p["cast_x"] = 0
	if cd["c"] == Data.RED and cd["fx"] in [Data.FX_BOLT, Data.FX_FIREBALL, Data.FX_PYROCLASM, Data.FX_INFERNO, Data.FX_FLAME]:
		v += ember()  # Ember Maw.
	if cd["k"] == Data.ENCHANTMENT and cd["fx"] != Data.FX_CONTROL:
		if cd["fx"] == Data.FX_ARTIFACT:
			# Duelyst artifacts: a few at once; one more than that breaks the oldest.
			var arts: Array = p["ench"].filter(func(e): return Data.CARDS[e[0]]["fx"] == Data.FX_ARTIFACT)
			if arts.size() >= Data.DUELYST_ARTIFACTS:
				p["graveyard"].append(arts[0][0])
				p["ench"].erase(arts[0])
		if cd["fx"] in [Data.FX_WEAPON, Data.FX_ARMOR, Data.FX_SHIELD_ITEM]:
			# One item per slot: the new one replaces the old.
			for j in range(p["ench"].size() - 1, -1, -1):
				if Data.CARDS[p["ench"][j][0]]["fx"] == cd["fx"]:
					p["graveyard"].append(p["ench"][j][0])
					p["ench"].remove_at(j)
		if cd["fx"] == Data.FX_THOUGHTSEIZE:
			# Thoughtseize: locks the card the enemy last cast; its caster loses v life.
			_enchant(p, id, o.get("last_cast", -1))
			_lose_life(p, v)
		else:
			_enchant(p, id)
			if cd["fx"] == Data.FX_ARTIFACT and cd.has("dur") and (p.get("cast_en", 0) > 0 or p.get("cast_up", false)):
				# Enabled (or empowered) when cast: one more durability (the Book of Tranquility: 3).
				for e in p["ench"]:
					if e[0] == id:
						e[2] += 1
		_fx(p["x"], p["y"], FX_MANA, cd["c"])
		return
	match cd["fx"]:
		Data.FX_SET_LIFE:
			p["life"] = v  # Blessed Wind: up or down to v.
			_fx(p["x"], p["y"], FX_HEAL, cd["c"])
		Data.FX_GAIN_LIFE:
			_gain_life(p, v)
			_fx(p["x"], p["y"], FX_HEAL, cd["c"])
		Data.FX_EXILE:
			var c := _nearest_creature(p["x"], p["y"], 1 - i, 1 << 40, true, -1, false, true)
			if _retro(c, i):
				c = {}  # Cowardice sent it back.
			if not c.is_empty():
				_gain_life(o, _power(c))
				_fx(c["x"], c["y"], FX_HEAL, Data.WHITE)
				_remove_creature(c)
		Data.FX_SHIELD:
			p["shield"] = v
		Data.FX_BOUNCE:
			var c := _nearest_creature(p["x"], p["y"], 1 - i, 1 << 40, true, -1, false, true)
			if _retro(c, i):
				c = {}  # Cowardice sent it back.
			if not c.is_empty():
				_fx(c["x"], c["y"], FX_WAVE, Data.BLUE)
				_force_respawn(c)  # Unsummon: it respawns now.
		Data.FX_FREEZE:
			if o["st"] != ST_DEAD and o["inv"] <= 0 and o["shield"] <= 0:
				o["frozen"] = v
				o["cast"] = -1  # Freezing does stop a spell.
				o["st"] = ST_IDLE
				o["st_t"] = 0
			_fx(o["x"], o["y"], FX_FREEZE, Data.BLUE)
			var frozen := 0
			while frozen < 2:
				var c := _nearest_creature(p["x"], p["y"], 1 - i, 1 << 40, true, -1, true, true)
				if _retro(c, i):
					continue  # Cowardice sent it back.
				if c.is_empty():
					break
				c["frozen"] = Data.FREEZE_CREATURES
				_fx(c["x"], c["y"], FX_FREEZE, Data.BLUE)
				frozen += 1
		Data.FX_HYMN:
			for n in v:
				_drain_one_mana(o)
			_fx(o["x"], o["y"], FX_DRAIN, Data.BLACK)
		Data.FX_MANA_SHORT:
			for k in o["mana"].size():
				o["mana"][k] = 0
			_fx(o["x"], o["y"], FX_DRAIN, Data.BLUE)
		Data.FX_DISENCHANT:
			var dj := _newest_non_artifact(o)
			if dj >= 0:
				_fx(o["x"], o["y"], FX_WAVE, Data.WHITE)
				_dispel(1 - i, dj)
		Data.FX_JUND_CHARM:
			_jund_charm(i, p, o, v)
		Data.FX_CONSUMPTION:
			# Golgari Charm: Consumption: the enemy's oldest podium enchantment.
			for j in o["ench"].size():
				if not Data.is_equipment(o["ench"][j][0]):
					_fx(o["x"], o["y"], FX_WAVE, Data.BLACK)
					_dispel(1 - i, j)
					break
		Data.FX_GOLGARI_DOMINANCE:
			# Golgari Charm: Dominance: one free regenerate for every creature of ours (no stacking).
			for c in s["cr"]:
				if c["own"] == i and c["st"] != CR_DEAD:
					c["regen_charge"] = 1
					_fx(c["x"], c["y"], FX_HEAL, Data.GREEN)
		Data.FX_ESPER_CHARM:
			# Esper Charm: life, the enemy's newest enchantment, and our gold permanents come back.
			_gain_life(p, v)
			_fx(p["x"], p["y"], FX_HEAL, Data.WHITE)
			var ej := _newest_non_artifact(o)
			if ej >= 0:
				_fx(o["x"], o["y"], FX_WAVE, Data.WHITE)
				_dispel(1 - i, ej)
			_esper_return(i, p)
		Data.FX_DESPAIR:
			# Shard of Despair: up to v of the enemy's mana, the fullest line first each time.
			for n in v:
				_drain_one_mana(o)
			_fx(o["x"], o["y"], FX_DRAIN, cd["c"])
		Data.FX_HATE:
			# Shard of Hate: every enemy enchantment (equipment stays).
			_fx(o["x"], o["y"], FX_WAVE, cd["c"])
			for j in range(o["ench"].size() - 1, -1, -1):
				if not Data.is_equipment(o["ench"][j][0]):
					_dispel(1 - i, j)
		Data.FX_FOCUS:
			_focus(i, p, p.get("cast_x", 0))
		Data.FX_SERENITY:
			o["serene"] = maxi(o.get("serene", 0), v)
			_fx(o["x"], o["y"], FX_WAVE, cd["c"])
		Data.FX_FORCE_RESPAWN:
			for tgt in targets(i, p["x"], p["y"], cd["aim"]):
				var c := find_creature(tgt)
				if c.is_empty() or not _alive(c):
					continue
				# The price: a card off the top of our graveyard per point of its power (as it was). Without
				# that many it fizzles: the mana's spent and nothing happens.
				var price: int = maxi(_power(c), 0)
				if p["graveyard"].size() < price:
					_fx(p["x"], p["y"], FX_DRAIN, cd["c"])
					continue
				for n in price:
					p["graveyard"].pop_back()
				_force_respawn(c)
		Data.FX_GUILE:
			# Mage's Guile: your creature closest to you can't be targeted by enemy spells until it
			# respawns.
			var c := _nearest_creature(p["x"], p["y"], i, 1 << 40, true)
			if _retro(c, i):
				c = {}
			if not c.is_empty():
				c["tkw"] = c.get("tkw", 0) | Data.KW_HEXPROOF
				_fx(c["x"], c["y"], FX_HEAL, Data.BLUE)
		Data.FX_COUNTER, Data.FX_SPELLJACK:
			# Counterspell: the enemy's spell being cast is gone (its mana spent). Spelljack: it goes
			# off for us instead.
			var stolen: int = o["cast"]
			if stolen >= 0 and counterable(stolen, id):
				o["cast"] = -1
				_fx(o["x"], o["y"], FX_DRAIN, Data.BLUE)
				if cd["fx"] == Data.FX_SPELLJACK:
					p["cast_x"] = o.get("cast_x", 0)
					p["cast_up"] = o.get("cast_up", false)
					p["cast_maxed"] = false
					_resolve(i, p, stolen)
		Data.FX_TIME_STRETCH:
			if o["st"] != ST_DEAD:
				o["stretch"] = maxi(o.get("stretch", 0), v)
				if o["st"] in [ST_WALK, ST_BLOCK]:
					o["st"] = ST_IDLE
				_fx(o["x"], o["y"], FX_FREEZE, Data.BLUE)
		Data.FX_DELUGE:
			# Deluge: every creature on the ground, both sides, frozen for v frames.
			for c in s["cr"]:
				if _alive(c) and not _flies(c):
					c["frozen"] = maxi(c["frozen"], v)
					_fx(c["x"], c["y"], FX_FREEZE, Data.BLUE)
		Data.FX_CLONE:
			# Clone: a copy of the creature closest to us (either side, not a legendary) for us.
			var best := {}
			var best_d := 0
			for c in s["cr"]:
				var ccd: Dictionary = Data.CARDS[c["card"]]
				if not _alive(c) or ccd.get("unique", false) or ccd.get("legend", false):
					continue
				var d := FMath.dist2(p["x"], p["y"], c["x"], c["y"])
				if best.is_empty() or d < best_d:
					best = c
					best_d = d
			if _retro(best, i):
				best = {}
			if not best.is_empty() and creatures_toward_cap(i) < max_creatures():
				p["cast_up"] = false
				_resolve(i, p, best["card"])
		Data.FX_PUMP:
			# Dwarvish Arm Day / Leg Day: +pp/+pt on your creature closest to you until it respawns.
			var sk := _cast_key(p, id)
			var c := _nearest_creature(p["x"], p["y"], i, 1 << 40, true, -1, false, false, sk)
			if _retro(c, i):
				c = {}
			if not c.is_empty():
				_mark_spell(c, sk)
				c["tpow"] = c.get("tpow", 0) + int(cd.get("pp", 0))
				c["ttough"] = c.get("ttough", 0) + int(cd.get("pt", 0))
				_fx(c["x"], c["y"], FX_HEAL, cd["c"])
		Data.FX_REMEMBRANCE:
			# Dwarvish Remembrance: the newest creature cards in our graveyard go to our Remembrance pile.
			var moved := 0
			for j in range(p["graveyard"].size() - 1, -1, -1):
				if moved >= v:
					break
				if Data.CARDS[p["graveyard"][j]]["k"] == Data.CREATURE:
					p["remembrance"].append(p["graveyard"][j])
					p["graveyard"].remove_at(j)
					moved += 1
			_fx(p["x"], p["y"], FX_WAVE, cd["c"])
		Data.FX_DRAGONSTORM:
			# Dragonstorm: the most expensive Dragon in our book comes into play, once plus Storm.
			var dragon := _best_dragon(p)
			for n in 1 + p.get("storm", 0):
				if dragon < 0 or creatures_toward_cap(i) >= max_creatures():
					break
				p["cast_up"] = false
				_resolve(i, p, dragon)
			p["storm"] = 0
		Data.FX_ETERNAL:
			if p.get("cast_x", 0) == 1 and creatures_toward_cap(i) < max_creatures():
				p["cast_up"] = false
				_resolve(i, p, cd["summons_id"])  # The 5/5 flying Eternal Dragon.
			else:
				_drop_mana_shards({"x": p["x"], "y": p["y"], "own": i}, cd["c"], v)  # 3 small crystals by the caster.
		Data.FX_SLAGSTORM:
			# Slagstorm: with creatures of our own, v to every creature; with none, v to each wizard.
			_fx(p["x"], p["y"], FX_BOOM, Data.RED)
			if _count_creatures(i) > 0:
				for c in s["cr"].duplicate():
					if _alive(c):
						hurt_creature(c, v, -1, i)
			else:
				for k in 2:
					var w: Dictionary = s["players"][k]
					hurt_wizard(k, v, w["x"], w["y"] - ONE, false, true)
		Data.FX_SCREAM:
			# Shard of the Scream: every creature that isn't an Elf, both sides; no wizards.
			_fx(p["x"], p["y"], FX_WAVE, cd["c"])
			for c in s["cr"].duplicate():
				if _alive(c) and not Data.has_type(c["card"], Data.tribe(id)):
					hurt_creature(c, v, -1, i)
		Data.FX_DWARF_TRANQ:
			# Dwarvish Tranquility: every enchantment on both sides (equipment stays), and v life lost
			# for each one.
			_fx(p["x"], p["y"], FX_WAVE, Data.GREEN)
			var gone := 0
			for k in 2:
				for j in range(s["players"][k]["ench"].size() - 1, -1, -1):
					if not Data.is_equipment(s["players"][k]["ench"][j][0]):
						_dispel(k, j)
						gone += 1
			if gone > 0:
				_lose_life(p, gone * v)
		Data.FX_TRANQUILITY:
			# Every enchantment on both sides; equipment stays.
			_fx(p["x"], p["y"], FX_WAVE, Data.GREEN)
			for k in 2:
				for j in range(s["players"][k]["ench"].size() - 1, -1, -1):
					if not Data.is_equipment(s["players"][k]["ench"][j][0]):
						_dispel(k, j)
		Data.FX_TERROR:
			var c := _nearest_creature(p["x"], p["y"], 1 - i, 1 << 40, true, Data.BLACK, false, true)
			if _retro(c, i):
				c = {}  # Cowardice sent it back.
			if not c.is_empty():
				_fx(c["x"], c["y"], FX_DRAIN, Data.BLACK)
				_kill_creature(c, -1, false)
		Data.FX_THRASH:
			# Thrash: our creature closest to us hits the enemy's farthest target for its power.
			var mine := _nearest_creature(p["x"], p["y"], i, 1 << 40, true)
			if not mine.is_empty():
				_fx(mine["x"], mine["y"], FX_BURN, Data.RED)
				_engulf(i, p["x"], p["y"], _power(mine), Data.T_ENEMY | Data.T_FARTHEST)
		Data.FX_TOKEN:
			# Threat: a token in front of us, like a summoned creature.
			var tok := Data.card_id_any(str(cd.get("token_card", "")))
			if tok >= 0:
				var d := 60 * ONE
				_spawn_creature(tok, i, p["x"] + FMath.cos_a(p["face"]) * d / TRIG, p["y"] + FMath.sin_a(p["face"]) * d / TRIG, p["face"], p["y"])
		Data.FX_STONEGLARE:
			# Vraska's Stoneglare: the nearest enemy creature is destroyed; we gain its toughness in
			# life, and its shards fly to just behind us.
			var c := _nearest_creature(p["x"], p["y"], 1 - i, 1 << 40, true, -1, false, true)
			if _retro(c, i):
				c = {}  # Cowardice sent it back.
			if not c.is_empty():
				var tough := maxi(_toughness(c), 0)
				var before: int = s["shards"].size()
				_fx(c["x"], c["y"], FX_DRAIN, Data.BLACK)
				_kill_creature(c, -1, false)
				_gain_life(p, tough)
				_fx(p["x"], p["y"], FX_HEAL, Data.GREEN)
				var back: int = -1 if i == 0 else 1
				for k in range(before, s["shards"].size()):
					var sh: Array = s["shards"][k]
					var n: int = k - before
					sh[0] = clampi(p["x"] / ONE + back * (45 + (n / 4) * 18), 12, Data.ARENA_W - 12) * ONE
					sh[1] = clampi(p["y"] / ONE + (n % 4) * 20 - 30, 12, Data.ARENA_H - 12) * ONE
		Data.FX_DRAIN:
			if o["st"] != ST_DEAD:
				_lose_life(o, v)
				_gain_life(p, v)
				_fx(o["x"], o["y"], FX_DRAIN, Data.BLACK)
				_fx(p["x"], p["y"], FX_HEAL, Data.BLACK)
		Data.FX_SPELL:
			_cast_spell(i, p, cd)
		Data.FX_DUELYST_SPELL:
			_duelyst_spell(i, p, id)
		Data.FX_RUN_WILD:
			# Your creature closest to you: trample, regenerate and attacker until it respawns.
			var sk := _cast_key(p, id)
			var c := _nearest_creature(p["x"], p["y"], i, 1 << 40, true, -1, false, false, sk)
			if _retro(c, i):
				c = {}  # Cowardice sent it back.
			if not c.is_empty():
				_mark_spell(c, sk)
				c["tkw"] = c.get("tkw", 0) | Data.KW_TRAMPLE
				c["tregen"] = v
				c["trole"] = Data.ATTACKER
				_fx(c["x"], c["y"], FX_HEAL, cd["c"])
		Data.FX_OVERRUN:
			# All your creatures: +3/+3, trample, and attack, until they respawn.
			_fx(p["x"], p["y"], FX_WAVE, cd["c"])
			var sk := _cast_key(p, id)
			for c in s["cr"]:
				if c["own"] == i and _alive(c) and not has_spell(c, sk):
					_mark_spell(c, sk)
					c["tbuff"] = c.get("tbuff", 0) + v
					c["tkw"] = c.get("tkw", 0) | Data.KW_TRAMPLE
					c["trole"] = Data.ATTACKER
					c["invest_t"] = c.get("invest_t", 0) + _spell_cost
					_fx(c["x"], c["y"], FX_HEAL, cd["c"])
		Data.FX_FLAME:
			_engulf(i, p["x"], p["y"], v, cd["aim"])
			if cd.get("heal", 0) > 0:
				_gain_life(p, int(cd["heal"]))  # Lightning Helix.
				_fx(p["x"], p["y"], FX_HEAL, Data.WHITE)
			if cd.get("cascade", false):
				_cascade(i, p, cd["cost"], id)  # Bituminous Blast.
		Data.FX_MISSILES:
			# Scorching Missile: one missile of v at the enemy wizard; it homes in, so only a block
			# (which halves it) stops it.
			_shoot_at(i, p, SHOT_MISSILE, Data.MISSILE_SPEED, v + ember(), TARGET_ENEMY_WIZARD, cd["aim"])
		Data.FX_ESHIELD:
			p["aura"] += v
			_fx(p["x"], p["y"], FX_WAVE, Data.BLUE)
		Data.FX_PLAGUE_WINDS:
			_fx(p["x"], p["y"], FX_WAVE, Data.BLACK)
			for c in s["cr"].duplicate():
				if _alive(c):
					_fx(c["x"], c["y"], FX_DRAIN, Data.BLACK)
					_kill_creature(c, -1, false)
		Data.FX_HELLFIRE:
			# Every non-black creature is destroyed; the caster pays v + 1 a body in life.
			_fx(p["x"], p["y"], FX_BOOM, Data.BLACK)
			var killed := 0
			for c in s["cr"].duplicate():
				if _alive(c) and not color_is(c["card"], Data.BLACK, true):
					_fx(c["x"], c["y"], FX_DRAIN, Data.BLACK)
					_kill_creature(c, -1, false)
					killed += 1
			_lose_life(p, v + killed)
			_fx(p["x"], p["y"], FX_BURN, Data.BLACK)
		Data.FX_INFEST:
			# Every creature -v/-v until it respawns; whatever that leaves with no toughness dies.
			_fx(p["x"], p["y"], FX_WAVE, Data.BLACK)
			for c in s["cr"].duplicate():
				if not _alive(c) or _protected(c):
					continue
				c["tbuff"] = c.get("tbuff", 0) - v
				_fx(c["x"], c["y"], FX_DRAIN, Data.BLACK)
				if c["dmg"] >= _toughness(c):
					_kill_creature(c, -1)
		Data.FX_BIORHYTHM:
			# Both wizards: life = creatures they control (no creatures, no life).
			var counts := [_count_creatures(0), _count_creatures(1)]
			for k in 2:
				var w: Dictionary = s["players"][k]
				if w["st"] == ST_DEAD:
					continue
				var n: int = mini(counts[k], life_cap())
				_fx(w["x"], w["y"], FX_WAVE, Data.GREEN)
				if n < w["life"]:
					_lose_life(w, w["life"] - n)
				else:
					w["life"] = n
		Data.FX_PLACE_CRYSTAL:
			# An extra large crystal just in front of the caster: [x, y, colour, -1 (never fades),
			# 2 (a large crystal), owner].
			var x: int = p["x"] + FMath.cos_a(p["face"]) * 70 * ONE / TRIG
			var y: int = p["y"] + FMath.sin_a(p["face"]) * 70 * ONE / TRIG
			x = clampi(x, 20 * ONE, (Data.ARENA_W - 20) * ONE)
			y = clampi(y, 20 * ONE, (Data.ARENA_H - 20) * ONE)
			s["shards"].append([x, y, cd["c"], -1, 2, i])
			_fx(x, y, FX_SUMMON, cd["c"])
		Data.FX_GAIN_CRYSTAL:
			_fx(p["x"], p["y"], FX_ORB, -1)
			_gain_crystal(p)
		Data.FX_IRENCRAG:
			_feat(p, cd)
		Data.FX_WIND_CHANGE:
			_turn_wind()
		Data.FX_WIND_FREEZE:
			# The wind holds where it is for v frames.
			s["wind_t"] = maxi(s["wind_t"], v)
			s["wind_at"] = s["frame"]
		Data.FX_CRYSTAL_BREAK:
			# Gone; a new one comes after the wait they'd have had for picking it up.
			if not o["crystal"].is_empty():
				_fx(o["crystal"][0], o["crystal"][1], FX_BOOM, -1)
				o["crystal"] = []
				o["crystal_t"] = Data.CRYSTAL_STEP * (o["crystals"] + 1)
		Data.FX_BOLT:
			_shoot(i, p, SHOT_BOLT, Data.BOLT_SPEED, v, cd.get("aim", Data.T_ENEMY | Data.T_CLOSEST))
		Data.FX_FIREBALL:
			_shoot(i, p, SHOT_FIREBALL, Data.FIREBALL_SPEED, v, cd.get("aim", Data.T_ENEMY | Data.T_CLOSEST))
		Data.FX_PYROCLASM:
			_fx(p["x"], p["y"], FX_WAVE, Data.RED)
			var r := Data.PYRO_RADIUS * ONE
			for c in s["cr"].duplicate():
				if _alive(c) and FMath.dist2(p["x"], p["y"], c["x"], c["y"]) <= r * r:
					hurt_creature(c, v, -1, i)
		Data.FX_INFERNO:
			# Everything burns, the caster and their creatures too. It can't be dodged or blocked.
			_fx(p["x"], p["y"], FX_WAVE, Data.RED)
			for c in s["cr"].duplicate():
				if _alive(c):
					_fx(c["x"], c["y"], FX_BURN, Data.RED)
					hurt_creature(c, v, -1, i)
			for k in [1 - i, i]:
				var w: Dictionary = s["players"][k]
				_fx(w["x"], w["y"], FX_BURN, Data.RED)
				hurt_wizard(k, v, w["x"], w["y"] - ONE, false, true)
		Data.FX_GROWTH:
			# Giant Growth / Monstrous Growth: +v/+v on your creature closest to you, until it respawns.
			# (Plus South+: the closest one without this spell on it already.)
			var sk := _cast_key(p, id)
			var c := _nearest_creature(p["x"], p["y"], i, 1 << 40, true, -1, false, false, sk)
			if _retro(c, i):
				c = {}  # Cowardice sent it back.
			if not c.is_empty():
				_mark_spell(c, sk)
				c["tbuff"] = c.get("tbuff", 0) + v
				_fx(c["x"], c["y"], FX_HEAL, Data.GREEN)
		Data.FX_GUIDED, Data.FX_SPIRITUALIZE:
			# Guided Strike: +v/+0 and first strike; Spiritualize: lifesteal. On your creature closest
			# to you, until it respawns.
			var sk := _cast_key(p, id)
			var c := _nearest_creature(p["x"], p["y"], i, 1 << 40, true, -1, false, false, sk)
			if _retro(c, i):
				c = {}  # Cowardice sent it back.
			if not c.is_empty():
				_mark_spell(c, sk)
				if cd["fx"] == Data.FX_GUIDED:
					c["tpow"] = c.get("tpow", 0) + v
					c["tkw"] = c.get("tkw", 0) | Data.KW_FIRST_STRIKE
				else:
					c["tkw"] = c.get("tkw", 0) | Data.KW_LIFESTEAL
				_fx(c["x"], c["y"], FX_HEAL, Data.WHITE)
		Data.FX_HONOR:
			# Warrior's Honor: each of your creatures +v/+v until it respawns (Plus South+: not one
			# that already has it).
			var sk := _cast_key(p, id)
			for c in s["cr"]:
				if c["own"] == i and _alive(c) and not has_spell(c, sk):
					_mark_spell(c, sk)
					c["tbuff"] = c.get("tbuff", 0) + v
					c["invest_t"] = c.get("invest_t", 0) + _spell_cost
					_fx(c["x"], c["y"], FX_HEAL, Data.WHITE)
		Data.FX_RECKLESS:
			# Reckless Charge: +v/+0 and haste on your creature closest to you, until it respawns.
			var sk := _cast_key(p, id)
			var c := _nearest_creature(p["x"], p["y"], i, 1 << 40, true, -1, false, false, sk)
			if _retro(c, i):
				c = {}  # Cowardice sent it back.
			if not c.is_empty():
				_mark_spell(c, sk)
				c["tpow"] = c.get("tpow", 0) + v
				c["tkw"] = c.get("tkw", 0) | Data.KW_HASTE
				c["trole"] = Data.ATTACKER  # (The user's, 2026-11-27: it charges, whatever its role.)
				_fx(c["x"], c["y"], FX_BURN, Data.RED)
		Data.FX_THREATEN:
			var c := _nearest_creature(p["x"], p["y"], 1 - i, 1 << 40, true, -1, false, true)
			if _retro(c, i):
				c = {}  # Cowardice sent it back.
			if not c.is_empty():
				_threaten(c, i)
		Data.FX_INSURRECTION:
			_fx(p["x"], p["y"], FX_WAVE, Data.RED)
			for c in s["cr"].duplicate():
				if c["own"] == 1 - i and _alive(c) and not has_kw(c, Data.KW_HEXPROOF):
					_threaten(c, i)
		Data.FX_HURRICANE:
			_fx(p["x"], p["y"], FX_WAVE, Data.GREEN)
			for c in s["cr"].duplicate():
				if _alive(c) and _flies(c):
					hurt_creature(c, v, -1, i)
			for k in 2:
				var w: Dictionary = s["players"][k]
				hurt_wizard(k, 1, w["x"], w["y"] - ONE, false)
		Data.FX_CONTROL:
			var c := _nearest_creature(p["x"], p["y"], 1 - i, 1 << 40, true, -1, false, true)
			if not c.is_empty():
				# It's ours while the enchantment lasts: its portal moves to the mirror spot on our
				# half and it re-forms there.
				c["own"] = i
				c["town"] = -1
				c["px"] = Data.ARENA_W * ONE - c["px"]
				c["tgt"] = -1
				_fx(c["x"], c["y"], FX_WAVE, Data.BLUE)
				_vanish(c)
				_enchant(p, id, c["id"])


## Engulfing Flame for wizard i from (x, y): no projectile, the closest enemy (aim tags) just takes
## v (a block facing (x, y) stops it). The spell casts it from the caster, Goblin Arsonist from where
## it fell.
func _engulf(i: int, x: int, y: int, v: int, aim: int) -> void:
	var o: Dictionary = s["players"][1 - i]
	for tgt in targets(i, x, y, aim):
		if tgt >= 0:
			var c := find_creature(tgt)
			if _retro(c, i):
				c = {}  # Cowardice sent it back.
			if not c.is_empty():
				_fx(c["x"], c["y"], FX_BURN, Data.RED)
				hurt_creature(c, v, -1, i)
		elif tgt == TARGET_ENEMY_WIZARD:
			_fx(o["x"], o["y"], FX_BURN, Data.RED)
			hurt_wizard(1 - i, v, x, y, true, true)


## A spell of wizard i's targets creature c. Cowardice (either side's): c respawns instead and the
## spell does nothing to it (returns true). Retromancer: the spell costs its caster v damage.
func _retro(c: Dictionary, i: int) -> bool:
	if c.is_empty() or not _alive(c):
		return false
	if c["own"] == i:
		c["invest_t"] = c.get("invest_t", 0) + _spell_cost  # Our spell on it: more shards when it dies.
	for k in 2:
		for e in s["players"][k]["ench"]:
			if Data.CARDS[e[0]]["fx"] == Data.FX_COWARDICE and not ench_off(k, e):
				_fx(c["x"], c["y"], FX_WAVE, Data.BLUE)
				_force_respawn(c)
				return true
	var cd: Dictionary = Data.CARDS[c["card"]]
	if cd["fx"] != Data.FX_RETRO:
		return false
	var w: Dictionary = s["players"][i]
	_fx(c["x"], c["y"], FX_BURN, Data.RED)
	var before: int = w["life"]
	hurt_wizard(i, cd["v"], c["x"], c["y"], false, true)
	_no_mercy(i, c, before - w["life"])
	return false
	_fx(w["x"], w["y"], FX_BURN, Data.RED)


## Goblin King: every Goblin King in play gives +1/+1 to every Goblin (either side) but other Goblin
## Kings; a King gets its own +1/+1 only.
func _goblin_bonus(c: Dictionary) -> int:
	# Goblin King: +1/+1 to every other creature of its type (Goblin; Wyrmkin in the final game)
	# while it's alive; Kings themselves never get it.
	if Data.CARDS[c["card"]]["fx"] == Data.FX_GOBLIN_KING:
		return 0
	var n := 0
	for k in s["cr"]:
		if k != c and k["st"] != CR_DEAD and Data.CARDS[k["card"]]["fx"] == Data.FX_GOBLIN_KING 				and Data.has_type(c["card"], str(Data.CARDS[k["card"]].get("types", ["Goblin"])[0])):
			n += 1
	return n


## Threaten: creature c fights for wizard i until it respawns, with haste, as an attacker (so it
## goes for its owner). Its portal stays on its owner's half; it goes back to them as it re-forms.
func _threaten(c: Dictionary, i: int) -> void:
	if c.get("town", -1) < 0:
		c["town"] = c["own"]
	c["own"] = i
	c["tkw"] = c.get("tkw", 0) | Data.KW_HASTE
	c["trole"] = Data.ATTACKER
	c["chase"] = false
	c["tgt"] = -1
	c["foe"] = -1
	if c["st"] in [CR_FIGHT, CR_ATTACK]:
		c["st"] = CR_MOVE
		c["st_t"] = 0
	# Whatever was fighting or going for it lets go (it may be on their side now).
	for o in s["cr"]:
		if o["tgt"] == c["id"] or o["foe"] == c["id"]:
			o["tgt"] = -1
			o["foe"] = -1
			if o["st"] in [CR_FIGHT, CR_ATTACK]:
				o["st"] = CR_MOVE
				o["st_t"] = 0
	_fx(c["x"], c["y"], FX_BURN, Data.RED)


## Fires a spell from wizard i at its automatic targets (Data.T_* tags). Each shot homes in and
## always connects; one shot per target (T_NEAR / T_ALL can give several).
func _shoot(i: int, p: Dictionary, kind: int, speed: int, dmg: int, aim: int) -> void:
	for tgt in targets(i, p["x"], p["y"], aim):
		_shoot_at(i, p, kind, speed, dmg, tgt, aim)


func _shoot_at(i: int, p: Dictionary, kind: int, speed: int, dmg: int, tgt: int, aim: int) -> void:
	s["shots"].append({
		"x": p["x"], "y": p["y"] - 10 * ONE, "vx": 0, "vy": 0, "speed": speed,
		"own": i, "kind": kind, "dmg": dmg, "age": 0, "tgt": tgt, "aim": aim, "sorc": _sorcery_now,
		"cols": _spell_colors.duplicate(),
	})


## A Card Workshop sorcery: its effect (cd["eff"]) on each of its targets (cd["aim"] tags).
func _cast_spell(i: int, p: Dictionary, cd: Dictionary) -> void:
	var v: int = cd["v"]
	match cd["eff"]:
		"mana":
			_add_mana(p, cd["c"], v)
			_fx(p["x"], p["y"], FX_MANA, cd["c"])
			return
		"protect":
			p["shield"] = v * 60
			return
	for tgt in targets(i, p["x"], p["y"], cd["aim"]):
		if cd["eff"] == "damage":
			_shoot_at(i, p, SHOT_BOLT, Data.BOLT_SPEED, v, tgt, cd["aim"])
			continue
		var c := find_creature(tgt) if tgt >= 0 else {}
		if _retro(c, i):
			continue  # Cowardice sent it back.
		var wi: int = i if tgt == TARGET_OWN_WIZARD else 1 - i
		var w: Dictionary = s["players"][wi]
		match cd["eff"]:
			"heal":
				if not c.is_empty():
					c["dmg"] = maxi(c["dmg"] - v, 0)
					_fx(c["x"], c["y"], FX_HEAL, cd["c"])
				else:
					_gain_life(w, v)
					_fx(w["x"], w["y"], FX_HEAL, cd["c"])
			"destroy":
				if not c.is_empty():
					_fx(c["x"], c["y"], FX_DRAIN, cd["c"])
					_kill_creature(c, -1, false)
			"return":
				if not c.is_empty():
					_fx(c["x"], c["y"], FX_WAVE, cd["c"])
					_remove_creature(c)
			"freeze":
				if not c.is_empty():
					c["frozen"] = v * 60
					_fx(c["x"], c["y"], FX_FREEZE, Data.BLUE)
				elif w["st"] != ST_DEAD and w["shield"] <= 0:
					w["frozen"] = v * 60
					w["cast"] = -1
					w["st"] = ST_IDLE
					w["st_t"] = 0
					_fx(w["x"], w["y"], FX_FREEZE, Data.BLUE)
			"pump":
				if not c.is_empty():
					c["grow"] = 600
					c["gp"] = v
					_fx(c["x"], c["y"], FX_HEAL, cd["c"])
			"drain":
				var took := 0
				if not c.is_empty():
					took = hurt_creature(c, v, -1, i)
				elif w["st"] != ST_DEAD:
					took = mini(v, w["life"])
					_lose_life(w, v)
					_fx(w["x"], w["y"], FX_DRAIN, cd["c"])
				_gain_life(p, took)
				_fx(p["x"], p["y"], FX_HEAL, cd["c"])


## Wizard / creature codes used as targets: a creature id (>= 0), or one of these.
const TARGET_ENEMY_WIZARD := -1
const TARGET_OWN_WIZARD := -2


## Player i's automatic targets from (x, y) for an aim mask (see Data.T_*): creature ids and/or
## TARGET_ENEMY_WIZARD / TARGET_OWN_WIZARD. Empty if there's nothing that fits.
func targets(i: int, x: int, y: int, aim: int) -> Array:
	var enemy: bool = aim & Data.T_ENEMY or not (aim & (Data.T_ALLY | Data.T_CASTER))
	var ally: bool = aim & Data.T_ALLY
	var want_cr: bool = aim & Data.T_CREATURE or not (aim & Data.T_WIZARD)
	var want_wiz: bool = aim & Data.T_WIZARD or not (aim & Data.T_CREATURE)
	if aim & (Data.T_FLYING | Data.T_GROUND):
		want_cr = true
		want_wiz = aim & Data.T_WIZARD
	# Candidates: [code, distance squared].
	var cands := []
	if want_cr:
		for c in s["cr"]:
			if not _alive(c) or (c["own"] == i and not ally) or (c["own"] != i and not enemy):
				continue
			if c["own"] != i and has_kw(c, Data.KW_HEXPROOF):
				continue
			if _protected(c):
				continue  # Protection from the spell's colour.
			if aim & Data.T_FLYING and not _flies(c):
				continue
			if aim & Data.T_GROUND and _flies(c):
				continue
			cands.append([c["id"], FMath.dist2(x, y, c["x"], c["y"])])
	var wizards := []
	if want_wiz and enemy and s["players"][1 - i]["st"] != ST_DEAD:
		var w: Dictionary = s["players"][1 - i]
		wizards.append([TARGET_ENEMY_WIZARD, FMath.dist2(x, y, w["x"], w["y"])])
	if aim & Data.T_CASTER or (want_wiz and ally and aim & Data.T_WIZARD):
		wizards.append([TARGET_OWN_WIZARD, 0])
	if aim & Data.T_ALL:
		return (cands + wizards).map(func(t): return t[0])
	if aim & Data.T_NEAR:
		var r := Data.NEAR_RANGE * ONE
		return (cands + wizards).filter(func(t): return t[1] <= r * r).map(func(t): return t[0])
	if aim & Data.T_FARTHEST:
		# The farthest creature; the wizard only if there's no creature to pick.
		var pool: Array = cands if not cands.is_empty() else wizards
		var best := []
		for t in pool:
			if best.is_empty() or t[1] > best[1]:
				best = t
		return [] if best.is_empty() else [best[0]]
	# Closest: the first thing in front of the caster, creature or wizard.
	var best := []
	for t in cands + wizards:
		if best.is_empty() or t[1] < best[1]:
			best = t
	return [] if best.is_empty() else [best[0]]


# --- Creatures ---

## Summons a creature at (x, y), kept on the owner's half; that spot becomes its portal. A
## backliner's portal is instead at the back wall of the owner's half, at the caster's height
## (`caster_y`), and it walks there.
func _spawn_creature(id: int, own: int, x: int, y: int, face: int, caster_y: int) -> void:
	var cd: Dictionary = Data.CARDS[id]
	var c := {
		"id": s["next_id"], "card": id, "own": own, "x": x, "y": y, "face": face,
		"px": 0, "py": 0,
		"p": cd["p"], "t": cd["t"], "dmg": 0, "grow": 0, "frozen": 0,
		"st": CR_FORM, "st_t": 0, "form": Data.SUMMON_FRAMES, "tgt": -1, "foe": -1, "returned": false, "elf_t": 0,
		"chase": false, "tkw": 0, "tregen": 0, "tbuff": 0, "tpow": 0, "trole": -1, "town": -1,
	}
	s["next_id"] += 1
	c["dshield"] = Data.has_kw(id, Data.KW_DIVINE_SHIELD)
	var st := summon_stats(own, id)
	c["p"] = st[0]
	c["t"] = st[1]
	var r := _radius(c)
	_clamp_pos(c, r / ONE)
	c["x"] = clamp_to_side(own, c["x"], r)
	c["px"] = c["x"]
	c["py"] = c["y"]
	if Data.role_of(id) == Data.BACKLINE:
		var back := r + Data.BACKLINE_MARGIN * ONE
		c["px"] = back if own == 0 else Data.ARENA_W * ONE - back
		c["py"] = clampi(caster_y, r, Data.ARENA_H * ONE - r)
	s["cr"].append(c)
	_fx(c["x"], c["y"], FX_SUMMON, cd["c"])
	var ow: Dictionary = s["players"][own]
	for wd in s["cr"]:
		# Essence Warden: another creature came into play, its owner gains life.
		if wd != c and _alive(wd) and int(Data.CARDS[wd["card"]].get("warden_life", 0)) > 0:
			var wp: Dictionary = s["players"][wd["own"]]
			if wp["st"] != ST_DEAD:
				_gain_life(wp, int(Data.CARDS[wd["card"]]["warden_life"]))
				_fx(wd["x"], wd["y"], FX_HEAL, Data.GREEN)
	if int(ow.get("double_next", 0)) > 0 and Data.has_type(id, "Dwarf") and not cd.has("double_next"):
		# Thane of Training: this Dwarf comes in with three +1/+1 counters.
		add_counters(c, 3)
		ow["double_next"] = int(ow["double_next"]) - 1
		_fx(c["x"], c["y"], FX_HEAL, Data.GREEN)
	if cd.has("double_next"):
		ow["double_next"] = int(ow.get("double_next", 0)) + int(cd["double_next"])  # Thane of Training.
	if cd.get("memories", false) and int(ow.get("grudge_next", 0)) > 0:
		add_counters(c, int(ow["grudge_next"]))  # High King of Grudges: what Memories of the Body left it.
		ow["grudge_next"] = 0
	if cd.get("high_king", false):
		# A High King takes up one of the enemy's podiums while he's in play (like Elvish Tranquility).
		c["seal"] = _seal(1 - own)
		c["seal_of"] = 1 - own
		c["seal_mine"] = _seal(own)  # And one of its owner's own podiums too (the user's, 2026-11-27).
	if cd.get("spring_avatar", false):
		add_counters(c, goyf_types())  # Plus South+ Avatar of Spring: a counter per type in both graveyards.
	if cd["fx"] == Data.FX_GOYF and s["mode"] == Data.MODE_SOUTH_PLUS:
		# Tarmogoyf takes its count as +1/+1 counters, and the count starts again.
		add_counters(c, goyf_meter(own))
		ow["goyf_mark"] = [s["players"][0]["graveyard"].size(), s["players"][1]["graveyard"].size()]
	if cd["n"] == "Wraithling":
		for o in s["cr"]:
			if o["own"] == own and _alive(o) and Data.CARDS[o["card"]].get("on_wraithling", 0) > 0:
				o["pp"] = o.get("pp", 0) + int(Data.CARDS[o["card"]]["on_wraithling"])  # Black Solus.
	if s["frame"] < int(ow.get("kinetic_until", 0)) and not cd.get("egg", false):
		c["pp"] = c.get("pp", 0) + 1  # Kinetic Surge.
		c["pt"] = c.get("pt", 0) + 1
	var sh := item_of(ow, Data.FX_SHIELD_ITEM)
	if ow.get("guard_held", false) and not sh.is_empty() and Data.CARDS[sh[0]].get("hand", 0) and not cd.get("token", false):
		# Multani's Hand: summoned while holding guard, it grows on respawn; the Hand wears.
		c["pgrow"] = true
		_wear(ow, Data.FX_SHIELD_ITEM)
	for k in cd.get("random_traits", 0):
		_random_trait(c, k)
	if color_is(id, Data.RED, true):
		# Foundry Street Goblin: +1/+0 until it respawns for each other red creature of ours summoned.
		for f in s["cr"]:
			if f != c and f["own"] == own and _alive(f) and Data.CARDS[f["card"]]["fx"] == Data.FX_FOUNDRY:
				f["tpow"] = f.get("tpow", 0) + Data.CARDS[f["card"]]["v"]


## The base power and toughness creature card id would come out with for player own right now: the
## card's own, or for the Kings and the Avatars of Elves what they work out when they're summoned.
## (The spell menu shows these too.)
## `preview`: for the menu, also the live bonuses Tarmogoyf and Serra Avatar get once in play
## (they aren't part of their base, so they stay out of it at summon).
func summon_stats(own: int, id: int, preview := false) -> Array:
	var cd: Dictionary = Data.CARDS[id]
	var pw: int = cd["p"]
	var tg: int = cd["t"]
	var elves := 0
	var top_p := 0
	var top_t := 0
	for o in s["cr"]:
		if o["own"] == own and o["st"] != CR_DEAD and Data.has_type(o["card"], Data.tribe(id)):
			elves += 1
			top_p = maxi(top_p, o["p"] + _obsession(o))
			top_t = maxi(top_t, o["t"] + _obsession(o))
	match cd["fx"]:
		Data.FX_KING_PROSPERITY:
			# Toughness = our other Elves in play - 3 + our Elvish Prosperities (at least 1).
			tg = maxi(elves - 3 + count_enchantment(own, Data.FX_PROSPERITY), cd["t"])  # (High Kings: at least 3.)
		Data.FX_KING_TRANQ:
			# Power = our other Elves in play - 3 + our Elvish Tranquilities (at least 1).
			pw = maxi(elves - 3 + count_enchantment(own, Data.FX_ELF_TRANQ), cd["p"])
		Data.FX_KING_OBSESSION:
			# Our highest-power Elf's power (base, Obsessions included) - 3 + our Elvish Obsessions, and
			# the same from the highest-toughness Elf for his toughness (at least 1 each).
			var obs := count_enchantment(own, Data.FX_OBSESSION)
			pw = maxi(top_p - 3 + obs, cd["p"])
			tg = maxi(top_t - 3 + obs, cd["t"])
		Data.FX_NONE when preview and cd.get("shadow", false):
			# Death's Shadow: what it would be right now (-X/-X, X = our life).
			pw -= int(s["players"][own]["life"])
			tg -= int(s["players"][own]["life"])
		Data.FX_GOYF:
			if preview:
				var g := goyf_meter(own) if s["mode"] == Data.MODE_SOUTH_PLUS else goyf_types()
				pw += g
				tg += g
		Data.FX_SERRA_AVATAR:
			if preview:
				var w: Dictionary = s["players"][own]
				pw += w["life"] + w["aura"]
				tg += w["life"] + w["aura"]
		Data.FX_ELF_AVATAR, Data.FX_RECONSTITUTED:
			# +v/+v per different Elf card (a King counts 2): Avatar of Elves counts the ones in our
			# graveyard (died this duel), Avatar Reconstituted the ones summoned this duel.
			var pl: Dictionary = s["players"][own]
			var n: int = cd["v"] * _elf_count(pl["graveyard"] if cd["fx"] == Data.FX_ELF_AVATAR else pl["summoned"], Data.tribe(id))
			if preview and cd.get("memories", false):
				n += int(pl.get("grudge_next", 0))  # (Memories of the Body: counters it will get.)
			pw += n
			tg += n
	if preview and cd.get("spring_avatar", false):
		pw += goyf_types()  # Avatar of Spring: the counters it will get.
		tg += goyf_types()
	return [pw, tg]


## Player i's creatures that count toward max_creatures() (everything but tokens).
## The most creatures a wizard can have out (tokens and summons that arrive on their own aside):
## MAX_CREATURES, or SOUTH_PLUS_CREATURES in Plus South+ (the user's, 2026-11-27).
func max_creatures() -> int:
	return SOUTH_PLUS_CREATURES if s["mode"] == Data.MODE_SOUTH_PLUS else MAX_CREATURES


## Plus South+: at most this many of one creature card (each form its own card) out at once.
func copies_out(i: int, id: int) -> int:
	var n := 0
	for c in s["cr"]:
		if c["own"] == i and c["card"] == id and c["st"] != CR_DEAD and not Data.CARDS[id].get("token", false):
			n += 1
	return n


func creatures_toward_cap(i: int) -> int:
	var n := 0
	for c in s["cr"]:
		if c["own"] == i and c["st"] != CR_DEAD and not Data.CARDS[c["card"]].get("token", false):
			n += 1
	return n


func _count_creatures(i: int) -> int:
	var n := 0
	for c in s["cr"]:
		if c["own"] == i and c["st"] != CR_DEAD:
			n += 1
	return n


## In play and solid: can fight, be fought and be hit.
static func _alive(c: Dictionary) -> bool:
	return c["st"] != CR_DEAD and c["st"] != CR_VANISH


func _flies(c: Dictionary) -> bool:
	return Data.CARDS[c["card"]]["fly"] or c.get("pfly", false) or c.get("tfly", false) or has_enchantment(c["own"], Data.FX_LEVITATION)


func flies(c: Dictionary) -> bool:
	return _flies(c)


## Whether creature c can go for creature o. Flyers and ground creatures pass each other by: a
## flyer only takes on flyers, and only flyers, ranged creatures and Reach take on a flyer.
func _can_fight(c: Dictionary, o: Dictionary) -> bool:
	if _busy(o, c):
		return false  # Fights are one-on-one: leave it be (walk round it).
	if has_kw(o, Data.KW_UNBLOCKABLE):
		return false  # Nothing can stop an unblockable creature.
	if _flies(o):
		return _can_hit_air(c)
	return not _flies(c) or has_kw(o, Data.KW_PROVOKE)  # Flyers come down to a provoker.


var _cur_spell := -1  # The sorcery being cast right now (Mind-Cage Oni copies it).


## The spell player i's Bloodbound spell casts instead, or -1: a Sunbreaker in play, else Geomancer's.
func _bb_swap(i: int) -> int:
	for o in s["cr"]:
		if o["own"] == i and _alive(o) and int(Data.CARDS[o["card"]].get("bb_swap_id", -1)) >= 0:
			return int(Data.CARDS[o["card"]]["bb_swap_id"])
	return int(s["players"][i].get("bb_set", -1))


## Player `owner`'s hidden Sentinels whose condition is `kind` ("summon", "attack", "spell") turn into
## their real card and their "reveal" effects go off (`ctx`: the creature that set them off).
func _sentinel_check(owner: int, kind: String, ctx: Dictionary) -> void:
	for o in s["cr"].duplicate():
		if o["own"] != owner or not _alive(o) or not o.has("sent_of"):
			continue
		var real: int = o["sent_of"]
		if str(Data.CARDS[real].get("sentinel", "")) != kind:
			continue
		o.erase("sent_of")
		o["card"] = real
		var st := summon_stats(owner, real)
		o["p"] = st[0]
		o["t"] = st[1]
		o["dshield"] = Data.has_kw(real, Data.KW_DIVINE_SHIELD)
		_fx(o["x"], o["y"], FX_SUMMON, Data.CARDS[real]["c"])
		_fx(o["x"], o["y"], FX_WAVE, Data.CARDS[real]["c"])
		if Data.CARDS[real].has("reveal"):
			var was := _summoned
			_summoned = ctx
			_duelyst_effects(owner, o, Data.CARDS[real]["reveal"])
			_summoned = was


## Enabling: a random card of player i's book (any page; not one already enabled ENABLE_MAX times
## this duel) is enabled: its next cast is the enabled version (a creature: +1/+1). The same card can
## be enabled twice in a row (it stacks). "en_used" counts each card's enables this duel.
func _enable(i: int, different := false) -> void:
	var p: Dictionary = s["players"][i]
	var used: Array = p.get("en_used", [])
	var pool := []
	for cat in 3:
		for id in p["book"][cat]:
			if used.count(id) < Data.ENABLE_MAX and not (different and id in p.get("enabled", [])):
				pool.append(id)
	if pool.is_empty():
		return
	var pick: int = pool[FMath.hash2(s["frame"] + p["crystals"] * 131 + used.size() * 17, 8821 + i) % pool.size()]
	used.append(pick)
	p["en_used"] = used
	var en: Array = p.get("enabled", [])
	en.append(pick)
	p["enabled"] = en
	p["en_last"] = [pick, s["frame"]]  # For the View: "Enabled: ..." over the wizard.
	for o in s["cr"]:
		if o["own"] != i and _alive(o) and int(Data.CARDS[o["card"]].get("fate_watch", 0)) > 0:
			_random_trait(o, used.size())  # Fate Watcher: the enemy enabled a card.
	_fx(p["x"], p["y"], FX_MANA, Data.CARDS[pick]["c"])


## How many enabled copies of book card id player p has waiting.
static func enabled_count(p: Dictionary, id: int) -> int:
	return p.get("enabled", []).count(id)


## How many stacks of a "the next one you cast" boost player p has right now (0 once its 5 s are up).
func next_stacks(p: Dictionary, key: String) -> int:
	return int(p.get(key + "_n", 0)) if s["frame"] < int(p.get(key + "_until", 0)) else 0


func _use_next(p: Dictionary, key: String) -> void:
	p[key + "_n"] = 0
	p[key + "_until"] = 0


## Frenzy: the card's, given (Diretide Frenzy), or from its owner's Furor Chakram.
func has_frenzy(c: Dictionary) -> bool:
	return int(Data.CARDS[c["card"]].get("frenzy", 0)) > 0 or c.get("pfrenzy", false) or ench_field(c["own"], "chakram") > 0


## Cryoblade: double damage to a stunned creature.
func _vs_stunned(a: Dictionary, b: Dictionary) -> int:
	return 2 if int(Data.CARDS[a["card"]].get("stun_double", 0)) > 0 and b.get("frozen", 0) > 0 else 1


## War Judicator: creature o is near a Judicator of its own side (enemy spells can't pick it).
func _judged(o: Dictionary) -> bool:
	var r := Data.NEAR_RANGE * ONE
	return s["cr"].any(func(j): return j["own"] == o["own"] and _alive(j) and int(Data.CARDS[j["card"]].get("judicator", 0)) > 0 \
		and j != o and FMath.dist2(j["x"], j["y"], o["x"], o["y"]) <= r * r)


## Grandmaster Z'ir: player i's general would die; if Z'ir is in play it dies instead and the general
## carries on with Z'ir's health.
func _zir_saves(i: int) -> void:
	var p: Dictionary = s["players"][i]
	for z in s["cr"]:
		if z["own"] == i and _alive(z) and int(Data.CARDS[z["card"]].get("zir", 0)) > 0:
			p["life"] = maxi(1, _toughness(z) - z["dmg"])
			_fx(p["x"], p["y"], FX_HEAL, Data.LYONAR)
			_kill_creature(z, -1, false)
			return


## o is in a fight with something other than c (so c can't target it or join in).
func _busy(o: Dictionary, c: Dictionary) -> bool:
	return o.get("st", -1) == CR_FIGHT and int(o.get("foe", -1)) != int(c.get("id", -2))


## Flyers, ranged creatures and Reach can fight flyers.
func _can_hit_air(c: Dictionary) -> bool:
	var fx: int = Data.CARDS[c["card"]]["fx"]
	return _flies(c) or fx == Data.FX_RANGED or has_kw(c, Data.KW_REACH)


func _radius(c: Dictionary) -> int:
	return CREATURE_R[Data.CARDS[c["card"]]["size"]] * ONE


## Damage creature c deals: doubled under its controller's Gratuitous Violence (not its power,
## everything it deals: blows, shots, Tephraderm's reflection).
func _dealt(c: Dictionary, dmg: int) -> int:
	if dmg > 0 and color_is(c["card"], Data.RED, true):
		dmg += ember()  # Ember Maw: red sources hit harder.
	return dmg * 2 if has_enchantment(c["own"], Data.FX_VIOLENCE) else dmg


## Ember Maw: extra damage for every red source, either side's (each Ember Maw in play adds its v).
func ember() -> int:
	var n := 0
	for c in s["cr"]:
		if c["st"] != CR_DEAD and Data.CARDS[c["card"]]["fx"] == Data.FX_EMBER:
			n += Data.CARDS[c["card"]]["v"]
	return n


func power(c: Dictionary) -> int:
	return _power(c)


func toughness(c: Dictionary) -> int:
	return _toughness(c)


## Creature c's keyword `bit`: from its card, or granted until it respawns ("tkw": Run Wild,
## Overrun...).
func has_kw(c: Dictionary, bit: int) -> bool:
	if bit == Data.KW_DOUBLE_STRIKE and Data.CARDS[c["card"]].has("infil_celerity") and infiltrated(c):
		return true  # Frosthorn Rhyno: Celerity while infiltrated.
	if bit == Data.KW_PROVOKE and ench_field(c["own"], "pavise") > 0:
		var gw: Dictionary = s["players"][c["own"]]
		if FMath.dist2(gw["x"], gw["y"], c["x"], c["y"]) <= (Data.NEAR_RANGE * ONE) * (Data.NEAR_RANGE * ONE):
			return true  # Sunbond Pavise: Provoke near its general.
	return Data.has_kw(c["card"], bit) or (c.get("tkw", 0) & bit) != 0 or (c.get("pkw", 0) & bit) != 0


## Duelyst Infiltrate: creature c is on its enemy's half of the court (or its owner has Denadoro).
func infiltrated(c: Dictionary) -> bool:
	var half := Data.ARENA_W / 2 * ONE
	if (c["own"] == 0 and c["x"] > half) or (c["own"] == 1 and c["x"] < half):
		return true
	return s["cr"].any(func(o): return o["own"] == c["own"] and _alive(o) and Data.CARDS[o["card"]].get("denadoro", 0) > 0)


## Creature c's role: its card's, unless something made it something else until it respawns
## ("trole": Overrun makes everyone an attacker).
func role_of(c: Dictionary) -> int:
	var r: int = c.get("trole", -1)
	return r if r >= 0 else Data.role_of(c["card"])


## Ends everything a creature was given "until it respawns" (it's re-forming at its portal).
func _clear_until_respawn(c: Dictionary) -> void:
	c["invest_t"] = 0
	c["tspells"] = []
	c["ttough"] = 0
	c["tkw"] = 0
	c["tregen"] = 0
	c["tbuff"] = 0
	c["tpow"] = 0
	c["tfly"] = false
	c["tinv"] = false
	c["archer_up"] = -1
	c["trole"] = -1
	if c.get("town", -1) >= 0:
		c["own"] = c["town"]  # Threaten ends: back to its owner.
		c["town"] = -1


## Creature c's walking speed (sub units a frame): everyone the same, 50% faster with haste (its
## own, granted, or from its owner's Fervor).
func _speed(c: Dictionary) -> int:
	if c.has("egg_of"):
		return 0  # An Egg sits where it was left.
	if Data.CARDS[c["card"]].get("wall", false) and not c.get("wall_free", false):
		return 0  # A Wall doesn't move (until Winter's Wake).
	if _aura_count(c["own"], "elyx") > 0:
		return Data.HASTE_SPEED * ONE * 4 / Data.CREATURE_SPEED_DIV  # Elyx Stormblade: ours move faster.
	var hasted := has_kw(c, Data.KW_HASTE) or has_enchantment(c["own"], Data.FX_FERVOR)
	return (Data.HASTE_SPEED if hasted else Data.BASE_SPEED) * ONE * 4 / Data.CREATURE_SPEED_DIV


func _power(c: Dictionary) -> int:
	# Fate Enchantment 8: every creature's base power is 1 (buffs still add on top).
	var base: int = 1 if ench_field(0, "one_power") + ench_field(1, "one_power") > 0 else c["p"] + _shadow(c) + _obsession(c) + _goyf(c) + _serra(c) + _dwarf_podium(c) + _pride(c) + _nobilis(c)
	var own: int = c["own"]
	var black := int(color_is(c["card"], Data.BLACK, true))
	return maxi(0, base + (c.get("gp", 3) if c["grow"] > 0 else 0) + ench_amount(own, Data.FX_CRUSADE) \
		+ ench_amount(own, Data.FX_UNHOLY) + black * count_enchantment(own, Data.FX_BAD_MOON) + c.get("tbuff", 0) \
		+ c.get("tpow", 0) + c.get("focus", 0) + c.get("perm", 0) + c.get("ctr", 0) + c.get("pp", 0) + _goblin_bonus(c) + _glaives(c) \
		+ (int(Data.CARDS[c["card"]].get("infil_pow", 0)) if Data.CARDS[c["card"]].has("infil_pow") and infiltrated(c) else 0) \
		+ _duelyst_pow(c))


## Dwarven Podium: +v/+v to its owner's Dwarves (as base power and toughness).
func _dwarf_podium(c: Dictionary) -> int:
	if not Data.has_type(c["card"], "Dwarf"):
		return 0
	return ench_amount(c["own"], Data.FX_DWARF_PODIUM)


## Serra Avatar: its owner's life + aura (as base power and toughness); 0 for anything else.
func _serra(c: Dictionary) -> int:
	if Data.CARDS[c["card"]]["fx"] != Data.FX_SERRA_AVATAR:
		return 0
	var w: Dictionary = s["players"][c["own"]]
	return w["life"] + w["aura"]


## Blessed Orator: +0/+v to its owner's other creatures while it lives.
func _orator(c: Dictionary) -> int:
	var n := 0
	for o in s["cr"]:
		if o != c and o["own"] == c["own"] and o["st"] != CR_DEAD and Data.CARDS[o["card"]]["fx"] == Data.FX_ORATOR:
			n += Data.CARDS[o["card"]]["v"]
	return n


## Divine Presence (either side's): damage of more than v is cut to v.
func _divine(dmg: int) -> int:
	for k in 2:
		for e in s["players"][k]["ench"]:
			if Data.CARDS[e[0]]["fx"] == Data.FX_DIVINE and not ench_off(k, e) and dmg > Data.CARDS[e[0]]["v"]:
				dmg = Data.CARDS[e[0]]["v"]
	return dmg


## Tarmogoyf: what its base power and toughness go up by: the number of card types (creature,
## sorcery, enchantment) among the cards in both graveyards. 0 for anything else.
## Death's Shadow: -X/-X, X = its owner's life now.
func _shadow(c: Dictionary) -> int:
	if not Data.CARDS[c["card"]].get("shadow", false):
		return 0
	return -int(s["players"][c["own"]]["life"])


func _goyf(c: Dictionary) -> int:
	if Data.CARDS[c["card"]]["fx"] != Data.FX_GOYF or s["mode"] == Data.MODE_SOUTH_PLUS:
		return 0  # (Plus South+: it got its counters when it was summoned instead.)
	return goyf_types()


## Plus South+ Tarmogoyf (the user's rule, 2026-11-27): when one is summoned it takes +1/+1 counters
## for the types among the cards put in either graveyard since its owner's last Tarmogoyf (or the
## duel's start), and the count starts again from there. Owner own's count right now.
func goyf_meter(own: int) -> int:
	return goyf_kinds(s["players"][own].get("goyf_mark", [0, 0]))


## Plus South+ Tarmogoyf's count (the user's, 2026-11-27): the kinds of card (creature, sorcery,
## enchantment, artifact; at most 4) among the cards put in either graveyard from index `from` on.
## No creature types, no Shapeshifter extra.
func goyf_kinds(from := [0, 0]) -> int:
	var kinds := 0
	for k in s["players"].size():
		var gy: Array = s["players"][k]["graveyard"]
		for j in range(mini(int(from[k]), gy.size()), gy.size()):
			var id: int = gy[j]
			if Data.CARDS[id]["k"] != Data.CREATURE and (Data.is_artifact(id) or Data.is_equipment(id)):
				kinds |= 8
			else:
				kinds |= 1 << int(Data.CARDS[id]["k"])
	var n := 0
	while kinds > 0:
		n += kinds & 1
		kinds >>= 1
	return n


## Tarmogoyf's count over both graveyards: sorcery and enchantment (1 each if any are there) plus
## every different creature type (Goblin, Elf, Hawk...; a card only ever counts its first type).
## "Creature" itself doesn't count, and there's no top.
func goyf_types(from := [0, 0]) -> int:
	var kinds := 0
	var seen := {}
	for k in s["players"].size():
		var pl: Dictionary = s["players"][k]
		var gy: Array = pl["graveyard"]
		for j in range(mini(int(from[k]), gy.size()), gy.size()):
			var id: int = gy[j]
			var cd: Dictionary = Data.CARDS[id]
			if cd["k"] == Data.CREATURE:
				var types: Array = cd.get("types", [])
				if "Shapeshifter" in types:
					seen["Shapeshifter%d_%d" % [k, j]] = true  # A Shapeshifter is always a type of its own.
				elif cd.get("all_types", false):
					for ty in types:
						seen[ty] = true  # Spring Caller: both of its types count.
				elif not types.is_empty():
					seen[types[0]] = true
			else:
				kinds |= 1 << int(cd["k"])
	var n := seen.size()
	while kinds > 0:
		n += kinds & 1
		kinds >>= 1
	return n


## Elvish Obsession: what creature c's base power and toughness go up by. Each of its owner's
## Obsessions and each King of Obsession they have in play give their Elves +1/+1; the King gets none.
func _obsession(c: Dictionary) -> int:
	return elf_bonus(c["own"], c["card"], c)


## The Obsession bonus a creature card id of player own's gets (see _obsession); `me` is the creature
## itself if it's in play (it never counts itself).
func elf_bonus(own: int, id: int, me := {}) -> int:
	if Data.CARDS[id]["fx"] == Data.FX_KING_OBSESSION:
		return 0
	var n := 0
	for e in s["players"][own]["ench"]:
		if Data.CARDS[e[0]]["fx"] == Data.FX_OBSESSION and not ench_off(own, e) and Data.has_type(id, Data.tribe(e[0])):
			n += Data.CARDS[e[0]].get("amt", 1)  # (A Dwarvish Obsession pumps Dwarves.)
	for o in s["cr"]:
		if o["own"] == own and o["st"] != CR_DEAD and o != me and Data.has_type(id, Data.tribe(o["card"])) \
				and Data.CARDS[o["card"]]["fx"] in [Data.FX_KING_OBSESSION, Data.FX_RECONSTITUTED]:
			n += 1  # A King of Obsession or Avatar Reconstituted: one more, for the other Elves.
		elif o["own"] == own and o["st"] != CR_DEAD and (o != me or Data.CARDS[o["card"]].get("lord_self", false)) and Data.CARDS[o["card"]].get("lord", 0) > 0 \
				and _lord_covers(o["card"], id):
			n += int(Data.CARDS[o["card"]]["lord"])  # A lord (High King of the Pact: Ogres, itself too) +1/+1.
	return n


func _toughness(c: Dictionary) -> int:
	var own: int = c["own"]
	var black := int(color_is(c["card"], Data.BLACK, true))
	return c["t"] + _shadow(c) + _obsession(c) + _goyf(c) + _orator(c) + _serra(c) + _dwarf_podium(c) + _pride(c) + (c.get("gp", 3) if c["grow"] > 0 else 0) + ench_amount(own, Data.FX_CRUSADE) \
		+ black * count_enchantment(own, Data.FX_BAD_MOON) + c.get("tbuff", 0) + c.get("ttough", 0) + c.get("focus", 0) + c.get("perm", 0) + c.get("ctr", 0) + c.get("pt", 0) + _goblin_bonus(c) \
		+ (_aura_count(own, "dervish_t") if Data.has_type(c["card"], "Dervish") else 0)


func _will_return(c: Dictionary) -> bool:
	return Data.CARDS[c["card"]]["fx"] == Data.FX_RETURNS and not c["returned"]


func find_creature(id: int) -> Dictionary:
	for c in s["cr"]:
		if c["id"] == id:
			return c
	return {}


## Nearest living, solid creature of `owner` within `max_d` (sub units) of (x, y).
## `include_forming` counts ones still appearing at their portal; `skip_color` leaves out a
## colour; `skip_frozen` leaves out frozen ones.
func _nearest_creature(x: int, y: int, owner: int, max_d: int, include_forming: bool, skip_color := -1, skip_frozen := false, skip_hexproof := false, skip_spell := -1) -> Dictionary:
	var best := {}
	var best_d := max_d * max_d if max_d < (1 << 30) else (1 << 62)
	for c in s["cr"]:
		if c["own"] != owner or not _alive(c):
			continue
		if skip_spell >= 0 and has_spell(c, skip_spell):
			continue  # Plus South+: it already has this spell on it.
		if not include_forming and c["st"] == CR_FORM:
			continue
		if skip_color >= 0 and color_is(c["card"], skip_color, true):  # (A Shapeshifter is spared too.)
			continue
		if skip_frozen and c["frozen"] > 0:
			continue
		if skip_hexproof and has_kw(c, Data.KW_HEXPROOF):
			continue
		if _protected(c):
			continue  # A spell of a colour it's protected from can't pick it.
		var d := FMath.dist2(x, y, c["x"], c["y"])
		if d < best_d:
			best_d = d
			best = c
	return best


## Deals damage to a creature; returns the damage actually taken (0 if its divine shield took it).
## `killer_id` is the creature dealing the damage (-1 if none); `src_wiz` the wizard behind it
## when it's a spell or a punch (-1 if none). Tephraderm uses both to hit back.
func hurt_creature(c: Dictionary, dmg: int, killer_id: int, src_wiz := -1) -> int:
	if not _alive(c):
		return 0
	if c.get("tinv", false) and dmg > 0:
		_fx(c["x"], c["y"], FX_BLOCK, Data.CARDS[c["card"]]["c"])
		return 0  # Boundless Courage: no damage until it respawns.
	if _protected(c):
		_fx(c["x"], c["y"], FX_BLOCK, Data.CARDS[c["card"]]["c"])
		return 0  # Protection from that colour (Oversoul of Dusk).
	if _sorcery_now and Data.CARDS[c["card"]]["fx"] == Data.FX_KING_TRANQ:
		_fx(c["x"], c["y"], FX_HEAL, Data.GREEN)
		return 0  # King of Tranquility: sorcery damage to him is 0.
	dmg = _shielded(c, dmg)
	if dmg <= 0:
		return 0
	c["dmg"] += dmg
	_fx(c["x"], c["y"], FX_HIT, -1)
	_twin_fang(c["own"])
	if c["dmg"] >= _toughness(c) or _deathtouch(killer_id):
		_kill_creature(c, killer_id)
	if Data.CARDS[c["card"]].has("on_hurt") and _hurt_depth < 8:
		_hurt_depth += 1
		_duelyst_effects(c["own"], c, Data.CARDS[c["card"]]["on_hurt"])  # Jade Monk, Battle Panddo, Nimbus.
		_hurt_depth -= 1
	_reflect(c, dmg, killer_id, src_wiz)
	return dmg


## The mana paid for the sorcery resolving right now (0 otherwise): a spell its caster puts on their
## own creature adds that much to the shards it drops when it dies (_retro). Set and cleared within
## one call, so it's never part of the state.
var _spell_cost := 0


## True while a sorcery (or a shot one fired) is dealing its damage. Set and cleared within one call,
## so it's never part of the state.
var _sorcery_now := false


## The colours of the card whose effect is happening right now (a spell resolving, its shots
## landing, an enchantment ticking), for protection from colours (Oversoul of Dusk). Set and
## cleared within one call, so it's never part of the state.
var _spell_colors: Array = []


## True if creature c has protection from a colour of the effect happening now.
func _protected(c: Dictionary) -> bool:
	var prot: Array = Data.CARDS[c["card"]].get("protect", [])
	if prot.is_empty():
		return false
	for col in _spell_colors:
		if col in prot:
			return true
	return false


## Divinity of Pride: +N/+N while its owner has the life it asks for (15+).
func _pride(c: Dictionary) -> int:
	var cd: Dictionary = Data.CARDS[c["card"]]
	if not cd.has("pride"):
		return 0
	return int(cd["pride_buff"]) if s["players"][c["own"]]["life"] >= int(cd["pride"]) else 0


## Nobilis of War: +N/+0 for each of its owner's (living) Nobilis to a creature of theirs that's on
## the enemy's half.
func _nobilis(c: Dictionary) -> int:
	var own: int = c["own"]
	if on_own_side(own, c["x"]):
		return 0
	var n := 0
	for o in s["cr"]:
		if o["own"] == own and _alive(o) and Data.CARDS[o["card"]].has("nobilis"):
			n += int(Data.CARDS[o["card"]]["nobilis"])
	return n


## True while a reflection is being dealt (so two Tephraderms don't bounce damage forever).
var _reflecting := false


## Tephraderm: the damage it took goes straight back to whatever dealt it, a creature or the
## wizard who cast the spell or threw the punch.
func _reflect(c: Dictionary, dmg: int, killer_id: int, src_wiz: int) -> void:
	if dmg <= 0 or _reflecting or Data.CARDS[c["card"]]["fx"] != Data.FX_REFLECT:
		return
	_reflecting = true
	dmg = _dealt(c, dmg)
	if killer_id >= 0:
		var k := find_creature(killer_id)
		if not k.is_empty() and _alive(k):
			hurt_creature(k, dmg, c["id"])
	elif src_wiz >= 0:
		var before: int = s["players"][src_wiz]["life"]
		hurt_wizard(src_wiz, dmg, c["x"], c["y"], false, true)
		_no_mercy(src_wiz, c, before - s["players"][src_wiz]["life"])
	_reflecting = false


## True if creature `id` (a damage source) has deathtouch.
func _deathtouch(id: int) -> bool:
	if id < 0:
		return false
	var k := find_creature(id)
	return not k.is_empty() and has_kw(k, Data.KW_DEATHTOUCH)


## Divine shield: the first damage a creature would take pops the shield instead.
func _shielded(c: Dictionary, dmg: int) -> int:
	dmg = _divine(dmg)
	if dmg > 0 and c.get("dshield", false):
		c["dshield"] = false
		_fx(c["x"], c["y"], FX_BLOCK, Data.WHITE)
		return 0
	return dmg


## Lifesteal: damage creature c dealt heals its owner.
func _lifesteal(c: Dictionary, dealt: int) -> void:
	if dealt > 0 and not c.is_empty() and has_kw(c, Data.KW_LIFESTEAL):
		var w: Dictionary = s["players"][c["own"]]
		if w["st"] != ST_DEAD:
			_gain_life(w, dealt, Data.CARDS[c["card"]].get("overflow", [Data.WHITE]))
			_fx(w["x"], w["y"], FX_HEAL, Data.BLACK)


## A creature dies. With Regenerate N ("regen") and N mana of its colour, its owner pays it
## instead and it re-forms whole at its portal; `can_regen` is false for "destroy" effects
## (Terror...), which regeneration can't save it from.
func _kill_creature(c: Dictionary, killer_id: int, can_regen := true) -> void:
	if _protected(c):
		return  # Protection from that colour: the spell can't destroy it.
	if c.has("egg_of"):
		# A destroyed Egg: what it held dies for good (no new egg).
		c["card"] = c["egg_of"]
		c.erase("egg_of")
		c["egg_dead"] = true
		can_regen = false
	if int(c.get("ctr", 0)) < 0 and c["t"] + int(c["ctr"]) <= 0:
		can_regen = false  # -1/-1 counters took all its toughness: nothing to regenerate.
	var regen: int = Data.CARDS[c["card"]].get("regen", 0)
	if regen <= 0:
		regen = c.get("tregen", 0)  # Granted until it respawns (Run Wild).
	if can_regen and regen <= 0 and _leader_out(c):
		regen = 1  # Ezuri / Invading King: another of its tribe of ours regenerates for 1 green.
	if Data.CARDS[c["card"]]["fx"] == Data.FX_RECONSTITUTED:
		can_regen = true  # Avatar Reconstituted's regeneration can't be taken away (not even by destroy).
	if can_regen and c.get("regen_charge", 0) > 0:
		# Golgari Charm: Dominance's free regenerate, used up now.
		c["regen_charge"] -= 1
		_regenerate(c)
		return
	if can_regen:
		var who: int = c["town"] if c.get("town", -1) >= 0 else c["own"]
		var p: Dictionary = s["players"][who]
		var line := pay_line(p, Data.CARDS[c["card"]])
		var grow: int = Data.CARDS[c["card"]].get("regen_grow", 0)
		if grow > 0 and Data.CARDS[c["card"]].get("regen", 0) > 0:
			# Deity of Scars: each regenerate so far costs it 1 more.
			regen = Data.CARDS[c["card"]]["regen"] + c.get("scars", 0) * grow
		var hyb: bool = Data.CARDS[c["card"]].has("hybrid")
		var own_ok: bool = regen > 0 and line >= 0 and (hybrid_mana(p, Data.CARDS[c["card"]]) if hyb else p["mana"][line]) >= regen
		# A gold regenerate (Trestle Troll): "regen_pay" [[colour, n], ...], every part paid.
		var rpay: Array = Data.CARDS[c["card"]].get("regen_pay", [])
		if not rpay.is_empty():
			own_ok = rpay.all(func(pc): return line_of(p, pc[0]) >= 0 and p["mana"][line_of(p, pc[0])] >= pc[1])
		# Loxodon Hierarch: 1 white + 1 green regenerates any of its owner's creatures. With both on
		# offer: the creature's own while there's more green than white, else the Hierarch's.
		var gl := line_of(p, Data.GREEN)
		var wl := line_of(p, Data.WHITE)
		var hier_ok: bool = _hierarch_out(who) and gl >= 0 and wl >= 0 and p["mana"][gl] >= 1 and p["mana"][wl] >= 1
		var use_own: bool = own_ok and (not hier_ok or p["mana"][gl] > p["mana"][wl])
		if use_own:
			if hyb and rpay.is_empty():
				pay_hybrid(p, Data.CARDS[c["card"]], regen)  # Any mix of its colours, fullest first.
			elif rpay.is_empty():
				p["mana"][line] -= regen
			else:
				for pc in rpay:
					p["mana"][line_of(p, pc[0])] -= pc[1]
			if grow > 0:
				# Deity of Scars: +1/+1 for good, and the next regenerate costs 1 more.
				c["scars"] = c.get("scars", 0) + 1
				c["p"] += grow
				c["t"] += grow
			_regenerate(c)
			return
		if hier_ok:
			p["mana"][gl] -= 1
			p["mana"][wl] -= 1
			_regenerate(c)
			return
	if int(Data.CARDS[c["card"]].get("return_once", 0)) > 0 and not c.get("returned_once", false):
		c["returned_once"] = true  # Snow Chaser: the first death, it comes back at its portal.
		_regenerate(c)
		return
	if Data.CARDS[c["card"]].get("duelyst", false) and has_kw(c, Data.KW_REBORN) and not c.get("egg_dead", false):
		# Duelyst Rebirth: it leaves an Egg that hatches back into it.
		_make_egg(c)
		return
	if has_kw(c, Data.KW_REBORN) and not c.get("reborn_used", false) and not Data.CARDS[c["card"]].get("duelyst", false):
		# Reborn: the first death brings it back at its portal with 1 toughness left.
		c["reborn_used"] = true
		_regenerate(c)
		c["dmg"] = maxi(_toughness(c) - 1, 0)
		return
	var killer := find_creature(killer_id) if killer_id >= 0 else {}
	if not killer.is_empty() and Data.CARDS[killer["card"]]["fx"] == Data.FX_KROVIKAN and killer["own"] != c["own"] \
			and Data.CARDS[c["card"]]["fx"] != Data.FX_RECONSTITUTED:
		# Krovikan Vampire: it dies as usual; when the vampire next respawns, it comes back for us.
		var was: int = c["town"] if c.get("town", -1) >= 0 else c["own"]
		killer["krov_take"] = killer.get("krov_take", []) + [[c["card"], c["px"], c["py"], was]]
	c["st"] = CR_DEAD
	# A body for its owner's count (the real owner, if someone had taken it).
	var dead_p: Dictionary = s["players"][c["town"] if c.get("town", -1) >= 0 else c["own"]]
	dead_p["deaths"] += 1
	_deathwatch(c)
	if Data.CARDS[c["card"]].get("remembered", false) or c.get("revenged", false):
		# Dwarven Cavalry, or a Demigod of Revenge that already came back: the Remembrance pile.
		dead_p["remembrance"].append(c["card"])
	elif not Data.CARDS[c["card"]].get("token", false):
		dead_p["graveyard"].append(c["card"])  # Tokens never go to the graveyard.
	if not c["card"] in dead_p.get("died", []):
		dead_p["died"].append(c["card"])
	c["st_t"] = 0
	_fx(c["x"], c["y"], FX_DEATH, Data.CARDS[c["card"]]["c"])
	_drop_shards(c)
	_liability(c)
	var owner_p: Dictionary = s["players"][c["town"] if c.get("town", -1) >= 0 else c["own"]]
	if Data.SEASON_WARDENS[owner_p.get("season", 0)] != "" and Data.CARDS[c["card"]]["n"] == Data.SEASON_WARDENS[owner_p.get("season", 0)]:
		owner_p["warden_lock"] = false  # The Warden died: the Winds are open again.
	if Data.CARDS[c["card"]]["fx"] == Data.FX_SOWER:
		_sower_release(c)  # The creature it took goes back.
	if Data.CARDS[c["card"]]["fx"] == Data.FX_KROVIKAN:
		_krovikan_release(c)  # What it took dies with it.
	if Data.CARDS[c["card"]].get("eternal", false):
		owner_p["eternal_died"] = true  # Eternal Dragon: the next one costs 5.
	if int(c.get("seal", -1)) >= 0:
		s["players"][int(c["seal_of"])]["sealed"].erase(c["seal"])  # A High King died: the podium is free.
		c["seal"] = -1
	if int(c.get("seal_mine", -1)) >= 0:
		s["players"][1 - int(c["seal_of"])]["sealed"].erase(c["seal_mine"])  # And his owner's.
		c["seal_mine"] = -1
	if Data.CARDS[c["card"]].get("high_king", false) and not c["card"] in owner_p.get("hk_dead", []):
		if not owner_p.has("hk_dead"):
			owner_p["hk_dead"] = []
		owner_p["hk_dead"].append(c["card"])
	if Data.CARDS[c["card"]].has("breaks_id") and Data.CARDS[c["card"]]["k"] == Data.CREATURE and not c["card"] in owner_p["broke"]:
		owner_p["broke"].append(c["card"])  # High King of the Pact died for good: its slot is High King of Memory.
	if Data.CARDS[c["card"]].get("mends", false):
		for bid in owner_p["broke"].duplicate():
			if int(Data.CARDS[bid].get("breaks_id", -1)) == c["card"]:
				owner_p["broke"].erase(bid)  # Spring Caller died: its slot is Avatar of Spring again.
	if Data.CARDS[c["card"]].get("memory_rattle", false):
		_tranquility_again(owner_p)
	if Data.CARDS[c["card"]].get("grudge_cycle", false):
		# High King of Grudges died: his slot starts over with the four Grudges, in a new random order.
		owner_p["gr_cast"] = []
		owner_p["gr_loops"] = int(owner_p.get("gr_loops", 0)) + 1  # (So the new order differs.)
		owner_p["legends"].erase(c["card"])
	if Data.CARDS[c["card"]]["fx"] == Data.FX_ELF_AVATAR:
		owner_p["eav_died"] = true  # She splits into her shards.
	elif Data.CARDS[c["card"]]["fx"] == Data.FX_ELF_MEMORY and owner_p.get("eav_cast", []).size() >= Data.AVATAR_SHARDS.size():
		owner_p["eav"] = 2  # Every shard has been cast: the slot is Avatar Reconstituted.
	elif Data.CARDS[c["card"]]["fx"] == Data.FX_RECONSTITUTED:
		# Avatar Reconstituted is gone for good: its caster dies on the spot, whatever their life.
		owner_p["aura"] = 0
		_lose_life(owner_p, owner_p["life"])
	if Data.CARDS[c["card"]].get("deathrattle", false):
		_deathrattle(c)
	if Data.CARDS[c["card"]].has("dw"):
		_duelyst_effects(c["own"], c, Data.CARDS[c["card"]]["dw"])  # Duelyst Dying Wish.
	if c.has("gdw"):
		var gdw: Array = c["gdw"]
		c.erase("gdw")
		_duelyst_effects(c["own"], c, gdw)  # A Dying Wish it was given (Ancient Grove, Auroraboros).
	if killer_id >= 0:
		var k := find_creature(killer_id)
		if not k.is_empty() and Data.CARDS[k["card"]]["fx"] == Data.FX_GROWS:
			k["p"] += 1
			k["t"] += 1


## Re-forms a creature whole at its portal. It gets a new id, so whatever was fighting or aiming
## at it treats it as gone (its Control Magic link follows it).
func _regenerate(c: Dictionary) -> void:
	var old: int = c["id"]
	c["id"] = s["next_id"]
	s["next_id"] += 1
	for pl in s["players"]:
		for e in pl["ench"]:
			if e[2] == old:
				e[2] = c["id"]
	for o in s["cr"]:
		if o.get("sower", -1) == old:
			o["sower"] = c["id"]  # A regenerated Sower of Temptation keeps what it took.
		if o.get("krov", -1) == old and o != c:
			o["krov"] = c["id"]  # So does a regenerated Krovikan Vampire.
	_fx(c["x"], c["y"], FX_HEAL, Data.CARDS[c["card"]]["c"])
	c["dmg"] = 0
	c["grow"] = 0
	c["frozen"] = 0
	c["dshield"] = has_kw(c, Data.KW_DIVINE_SHIELD)
	c["tgt"] = -1
	c["foe"] = -1
	c["chase"] = false
	c["x"] = c["px"]
	c["y"] = c["py"]
	c["hx"] = c["px"]
	c["hy"] = c["py"]
	c["st"] = CR_FORM
	c["st_t"] = 0
	c["form"] = Data.REFORM_FRAMES
	_fx(c["x"], c["y"], FX_SUMMON, Data.CARDS[c["card"]]["c"])
	_clear_until_respawn(c)
	_respawn_grow(c)
	_respawn_bolts(c)
	if Data.CARDS[c["card"]]["fx"] == Data.FX_KROVIKAN:
		_krovikan_raise(c)  # A regenerated vampire brings back what it killed, as on a respawn.


## True if Wild Growth (card id) would go off overgrown for player i: their line of its colour is at
## its full maximum (12 mono, 6 with two colours, 4 with three).
func wild_maxed(i: int, id: int) -> bool:
	var p: Dictionary = s["players"][i]
	var line := line_of(p, Data.CARDS[id]["c"])
	return Data.CARDS[id]["fx"] == Data.FX_WILD_GROWTH and line >= 0 and p["max_mana"][line] >= line_cap(p)


## Overgrown Wild Growth: a random Winds of Fate creature costing x or less that wasn't dealt into
## this duel's Winds, summoned for free. Nothing that fits: it fizzles.
func _wild_summon(i: int, p: Dictionary, x: int) -> void:
	var dealt := []
	for trio in s["winds"]:
		dealt.append_array(trio)
	var pool := []
	for n in Data.WINDS_POOL[Data.CREATURE]:
		var id := Data.card_id_any(n)
		if id >= 0 and not id in dealt and Data.CARDS[id]["cost"] <= x:
			pool.append(id)
	if pool.is_empty() or creatures_toward_cap(i) >= max_creatures():
		_fx(p["x"], p["y"], FX_DRAIN, Data.GREEN)  # Fizzled.
		return
	p["cast_up"] = false
	_resolve(i, p, pool[FMath.hash2(s["frame"], 6464 + i) % pool.size()])


## Forbidden Focus: +x/+x until it dies on our nearest creature, replacing a smaller Focus; one whose
## Focus is already x or more is passed over for the next nearest. Nobody left: it fizzles.
func _focus(i: int, p: Dictionary, x: int) -> void:
	var best := {}
	var best_d := 0
	for c in s["cr"]:
		if c["own"] != i or not _alive(c) or c.get("focus", 0) >= x:
			continue
		var d := FMath.dist2(p["x"], p["y"], c["x"], c["y"])
		if best.is_empty() or d < best_d:
			best = c
			best_d = d
	if x <= 0 or best.is_empty():
		_fx(p["x"], p["y"], FX_DRAIN, Data.GREEN)  # Fizzled: the mana's gone.
		return
	best["focus"] = x
	best["invest"] = x  # Forbidden Focus stays until it dies, and so do its shards.
	_fx(best["x"], best["y"], FX_HEAL, Data.GREEN)


## Avatar Reconstituted fires its bolts again each time it respawns.
func _respawn_bolts(c: Dictionary) -> void:
	if Data.CARDS[c["card"]]["fx"] == Data.FX_RECONSTITUTED:
		var i: int = c["own"]
		_avatar_bolts(i, s["players"][i], c)


## Rushwood Elemental and the like: a permanent +1/+1 each time it respawns at its portal.
## Ezuri, Renegade Leader's rally (when it's summoned and each time it respawns): our Elves, itself
## included, get +v/+v, trample and attacker until they respawn.
func _rally(leader: Dictionary) -> void:
	var v: int = Data.CARDS[leader["card"]]["v"]
	_fx(leader["x"], leader["y"], FX_WAVE, Data.GREEN)
	for c in s["cr"]:
		if c["own"] != leader["own"] or not _alive(c) or not Data.has_type(c["card"], Data.tribe(leader["card"])):
			continue
		c["tbuff"] = c.get("tbuff", 0) + v
		c["tkw"] = c.get("tkw", 0) | Data.KW_TRAMPLE
		c["trole"] = Data.ATTACKER
		_fx(c["x"], c["y"], FX_HEAL, Data.GREEN)


## Inferno Titan c arrives or respawns: v damage split at random among up to v enemy targets (like
## Bogardan Hellkite), and it eats all its owner's red mana for +1/+0 each until it respawns.
func _inferno_titan(c: Dictionary) -> void:
	var i: int = c["own"]
	_hellkite(i, c, Data.CARDS[c["card"]]["v"])
	var p: Dictionary = s["players"][i]
	var rl := line_of(p, Data.RED)
	if rl >= 0 and p["mana"][rl] > 0:
		c["tpow"] = c.get("tpow", 0) + p["mana"][rl]
		p["mana"][rl] = 0
		_fx(c["x"], c["y"], FX_BURN, Data.RED)


## Primeval Titan c: v large crystals of its colour just behind it (toward its owner's back wall),
## one above the other, like Untamed Wilds' (whoever walks over one gets it).
## Primeval Titan (the user's version): when it comes in and each time it respawns it makes v (2)
## tries. Each one, while its owner still has room for more mana (every line's maximum, counting the
## Titan crystals already lying there), is a large mana crystal of the colour they need next, just
## behind it; once they're maxed out, it's 3 damage to the farthest enemy (creature or general).
func _titan_crystals(c: Dictionary) -> void:
	var cd: Dictionary = Data.CARDS[c["card"]]
	var own: int = c["own"]
	var p: Dictionary = s["players"][own]
	var back: int = -1 if own == 0 else 1
	# Room left: every line's cap minus its maximum, less the crystals of ours already waiting.
	var room := 0
	for k in p["lines"].size():
		room += line_cap(p) - int(p["max_mana"][k])
	for sh in s["shards"]:
		if sh.size() > 5 and sh[4] == 2 and int(sh[5]) == own:
			room -= 1
	var strikes := 0
	for k in int(cd["v"]):
		if room <= 0:
			# Maxed out: a strike instead, a second apart, each at whatever is farthest by then.
			if not s.has("strikes"):
				s["strikes"] = []
			s["strikes"].append([own, c["id"], c["x"], c["y"], s["frame"] + strikes * Data.STRIKE_GAP, 3])
			strikes += 1
			continue
		if room > 0:
			room -= 1
			var col := _next_crystal_colour(p)
			var x: int = clampi(c["x"] + back * 50 * ONE, 20 * ONE, (Data.ARENA_W - 20) * ONE)
			var y: int = clampi(c["y"] + (k * 2 - 1) * 26 * ONE, 20 * ONE, (Data.ARENA_H - 20) * ONE)
			s["shards"].append([x, y, col, -1, 2, own])
			_fx(x, y, FX_SUMMON, col)
	_tick_strikes()  # The first one goes off now.


## The colour player p's next mana should go to: the next line in pick order that can still grow.
func _next_crystal_colour(p: Dictionary) -> int:
	var n: int = p["lines"].size()
	for j in n:
		var k: int = (p["crystals"] + j) % n
		if p["max_mana"][k] < line_cap(p):
			return p["lines"][k]
	return p["lines"][p["crystals"] % n]


## Waiting strikes ([owner, source creature id, x, y, frame, damage]): each goes off on its frame at
## the farthest enemy then (from the creature if it's still there, else from where it was).
func _tick_strikes() -> void:
	var due: Array = s.get("strikes", [])
	for j in range(due.size() - 1, -1, -1):
		var st: Array = due[j]
		if s["frame"] < int(st[4]):
			continue
		due.remove_at(j)
		var src := find_creature(int(st[1]))
		if src.is_empty() or not _alive(src):
			src = {"x": st[2], "y": st[3], "own": st[0], "id": -1}
		_titan_strike(src, int(st[5]))


## Primeval Titan, maxed out: dmg to the farthest enemy from it (a creature or the general).
func _titan_strike(c: Dictionary, dmg: int) -> void:
	var own: int = c["own"]
	var foe: Dictionary = s["players"][1 - own]
	var best := {}
	var best_d := -1
	if foe["st"] != ST_DEAD:
		best = foe
		best_d = FMath.dist2(c["x"], c["y"], foe["x"], foe["y"])
	for o in s["cr"]:
		if o["own"] != own and _alive(o):
			var d := FMath.dist2(c["x"], c["y"], o["x"], o["y"])
			if d > best_d:
				best = o
				best_d = d
	if best.is_empty():
		return
	_fx(best["x"], best["y"], FX_BOOM, Data.GREEN)
	if best.has("card"):
		hurt_creature(best, dmg, c["id"])
	else:
		hurt_wizard(1 - own, dmg, c["x"], c["y"], false, true, 0, c["id"])


func _respawn_grow(c: Dictionary) -> void:
	if int(Data.CARDS[c["card"]].get("respawn_ctr", 0)) != 0:
		add_counters(c, int(Data.CARDS[c["card"]]["respawn_ctr"]))  # High King of the Pact: -1/-1 each time.
	# Pendrell Mists (either side's, each one): respawning costs its controller 1 mana, or it's
	# destroyed.
	for k in 2:
		for e in s["players"][k]["ench"]:
			if Data.CARDS[e[0]]["fx"] == Data.FX_MISTS and not ench_off(k, e) and _alive(c):
				var w: Dictionary = s["players"][c["own"]]
				if total_mana(w) > 0:
					_drain_one_mana(w)
					_fx(c["x"], c["y"], FX_DRAIN, Data.BLUE)
				else:
					_kill_creature(c, -1, false)
	if not _alive(c):
		return
	if Data.CARDS[c["card"]]["fx"] == Data.FX_RENEGADE:
		_rally(c)
	if Data.CARDS[c["card"]]["fx"] == Data.FX_CARNOPHAGE:
		# Carnophage: its controller pays v life each time it re-forms (nothing stops it).
		var w: Dictionary = s["players"][c["own"]]
		if w["st"] != ST_DEAD:
			_lose_life(w, Data.CARDS[c["card"]]["v"])
			_fx(w["x"], w["y"], FX_DRAIN, Data.BLACK)
	if Data.CARDS[c["card"]]["fx"] == Data.FX_TITAN:
		_titan_crystals(c)  # Primeval Titan: more crystals each time it respawns.
	if Data.CARDS[c["card"]]["fx"] == Data.FX_INFERNO_TITAN:
		_inferno_titan(c)
	var hammer := ench_field(c["own"], "grow_all")
	if Data.CARDS[c["card"]]["fx"] == Data.FX_RESPAWN_GROW or c.get("pgrow", false) or hammer > 0:
		# Grows on respawn (Rushwood Elemental, or given by Multani's Hand): +1/+1, +2/+2 with the Hand
		# (a Duelyst Grow: its own +N/+N; Godhammer: +N/+N more for every creature).
		var n := 0
		if Data.CARDS[c["card"]]["fx"] == Data.FX_RESPAWN_GROW or c.get("pgrow", false):
			n = int(Data.CARDS[c["card"]].get("grow_n", 1))
			var sh := item_of(s["players"][c["own"]], Data.FX_SHIELD_ITEM)
			if not sh.is_empty() and Data.CARDS[sh[0]].get("hand", 0):
				n = 2
		if Data.CARDS[c["card"]]["fx"] == Data.FX_RESPAWN_GROW and s["cr"].any(func(o): return o["own"] == c["own"] \
				and _alive(o) and Data.CARDS[o["card"]].get("moloki", 0) > 0):
			n *= 2  # Moloki Huntress: friendly creatures grow twice.
		n += hammer
		c["p"] += n
		c["t"] += n
		_fx(c["x"], c["y"], FX_HEAL, Data.CARDS[c["card"]]["c"])


## No Mercy: creature c got `lost` damage through to wizard i; if i has No Mercy, c is destroyed.
func _no_mercy(i: int, c: Dictionary, lost: int) -> void:
	if lost <= 0 or c.is_empty() or not _alive(c) or not has_enchantment(i, Data.FX_NO_MERCY):
		return
	if s["players"][i].get("guard_hit", -1) == s["frame"]:
		return  # The hit was shielded: the creature is spared.
	_fx(c["x"], c["y"], FX_DRAIN, Data.BLACK)
	_kill_creature(c, -1, false)


## Liability (either side's): each one in play makes a dying creature's owner lose v. Tokens don't
## count.
func _liability(c: Dictionary) -> void:
	if Data.CARDS[c["card"]].get("token", false):
		return
	var loss := 0
	for k in 2:
		for e in s["players"][k]["ench"]:
			if Data.CARDS[e[0]]["fx"] == Data.FX_LIABILITY and not ench_off(k, e):
				loss += Data.CARDS[e[0]]["v"]
	var w: Dictionary = s["players"][c["town"] if c.get("town", -1) >= 0 else c["own"]]
	if loss > 0 and w["st"] != ST_DEAD:
		_lose_life(w, loss)
		_fx(w["x"], w["y"], FX_DRAIN, Data.BLACK)


## Avatar of Spring is summoned: +v/+v for each different creature its owner summoned before it, then
## a 1-damage homing bolt at a random enemy (creature or wizard) per point of power, one after the
## other; they can't be blocked.
func _spring(i: int, p: Dictionary, c: Dictionary) -> void:
	var v: int = Data.CARDS[c["card"]]["v"]
	var n: int = p["summoned"].size()
	p["warden_lock"] = true  # From now on the Winds offer only the Warden, until one dies.
	c["p"] += v * n
	c["t"] += v * n
	_avatar_bolts(i, p, c)


## Avatar of Elves: +v/+v for each different Elf card her owner has summoned this duel, 2v for a
## King; then the bolts, like Avatar of Spring.
func _elf_avatar(i: int, p: Dictionary, c: Dictionary) -> void:
	if Data.CARDS[c["card"]].get("no_bolts", false):
		return  # High King of Grudges (the user's, 2026-11-27): no battle cry any more.
	_avatar_bolts(i, p, c)  # (Her +v/+v came with her stats: summon_stats.)


## The different Elf cards in `cards` (p["summoned"], p["graveyard"]...), a King counting 2.
func _elf_count(cards: Array, tribe := "Elf") -> int:
	var n := 0
	var seen := []
	for id in cards:
		if Data.has_type(id, tribe) and not id in seen:
			seen.append(id)
			var fx: int = Data.CARDS[id]["fx"]
			if tribe != "Elf":
				n += int(Data.CARDS[id].get("grudge", 1))  # High King of Grudges: every Dwarf +1 (High Kings too).
				continue
			n += 2 if fx in [Data.FX_KING_PROSPERITY, Data.FX_KING_TRANQ, Data.FX_KING_OBSESSION] else 1
	return n


## Avatar Reconstituted arrives: +v/+v per different Elf summoned (like the Avatar of Elves), every
## enchantment on both sides goes (equipment stays), +1 maximum green mana for its owner, and the bolts.
func _reconstituted(i: int, p: Dictionary, c: Dictionary) -> void:
	_fx(c["x"], c["y"], FX_WAVE, Data.GREEN)
	for k in 2:
		for j in range(s["players"][k]["ench"].size() - 1, -1, -1):
			if not Data.is_equipment(s["players"][k]["ench"][j][0]):
				_dispel(k, j)
	var line := line_of(p, Data.GREEN)
	if line >= 0 and p["max_mana"][line] < line_cap(p):
		p["max_mana"][line] += 1
		p["mana"][line] += 1
	_avatar_bolts(i, p, c)


## True while an Avatar Reconstituted is in play (either side): no enchantments can be cast.
func _reconstituted_out() -> bool:
	for c in s["cr"]:
		if c["st"] != CR_DEAD and Data.CARDS[c["card"]]["fx"] == Data.FX_RECONSTITUTED:
			return true
	return false


## An Avatar's summoning: one unblockable 1-damage bolt per point of power, each at a random enemy
## (creature or wizard).
func _avatar_bolts(i: int, p: Dictionary, c: Dictionary) -> void:
	var shots := _power(c)
	for k in shots:
		var foes := []
		for o in s["cr"]:
			if o["own"] == 1 - i and _alive(o) and not has_kw(o, Data.KW_HEXPROOF):
				foes.append(o["id"])
		if s["players"][1 - i]["st"] != ST_DEAD:
			foes.append(TARGET_ENEMY_WIZARD)
		if foes.is_empty():
			break
		var tgt: int = foes[FMath.hash2(s["frame"] + k, 9393 + i) % foes.size()]
		_shoot_at(i, p, SHOT_MISSILE, Data.MISSILE_SPEED, 1, tgt, Data.T_ENEMY)
		var sh: Dictionary = s["shots"].back()
		sh["wait"] = k * Data.MISSILE_GAP
		sh["unblockable"] = true


## Gives creature c a random trait from Data.TRAIT_POOL that it doesn't have yet, for good ("pkw" /
## "pfly", kept through respawns). `salt` tells several picks for one creature apart.
func _random_trait(c: Dictionary, salt: int) -> void:
	var options := []
	for t in Data.TRAIT_POOL:
		var has: bool = _flies(c) if t == Data.TRAIT_FLYING else has_kw(c, t)
		if not has:
			options.append(t)
	if options.is_empty():
		return
	var pick: int = options[FMath.hash2(c["id"] * 13 + salt, s["frame"] + 4242) % options.size()]
	if pick == Data.TRAIT_FLYING:
		c["pfly"] = true
	else:
		c["pkw"] = c.get("pkw", 0) | pick
		if pick == Data.KW_DIVINE_SHIELD:
			c["dshield"] = true


## Bogardan Hellkite arrives: n damage split at random. It picks some of the enemy's creatures and
## their wizard at random, then hands out the points among those at random; each target takes its
## share as one hit. With no enemy creatures it all goes to the wizard.
func _hellkite(i: int, c: Dictionary, n: int) -> void:
	var pool := []
	for o in s["cr"]:
		if o["own"] == 1 - i and _alive(o):
			pool.append(o["id"])
	if s["players"][1 - i]["st"] != ST_DEAD:
		pool.append(-1)  # The enemy wizard.
	if pool.is_empty():
		return
	var h := FMath.hash2(c["id"] * 17, s["frame"] + 777)
	var picks := []
	var want: int = 1 + h % mini(n, pool.size())
	for k in want:
		var idx: int = FMath.hash2(c["id"] + k * 31, s["frame"] + 778) % pool.size()
		while pool[idx] in picks:
			idx = (idx + 1) % pool.size()
		picks.append(pool[idx])
	var share := {}
	for k in n:
		var t: int = picks[FMath.hash2(c["id"] + k * 13, s["frame"] + 779) % picks.size()]
		share[t] = share.get(t, 0) + 1
	for t in picks:
		if not share.has(t):
			continue
		if t == -1:
			var w: Dictionary = s["players"][1 - i]
			_fx(w["x"], w["y"], FX_BURN, Data.RED)
			hurt_wizard(1 - i, share[t], c["x"], c["y"], false, true)
		else:
			var o := find_creature(t)
			if not o.is_empty() and _alive(o):
				_fx(o["x"], o["y"], FX_BURN, Data.RED)
				hurt_creature(o, share[t], c["id"])


## The most expensive Dragon creature card in p's spell book (a multi-spell's forms count), or -1.
func _best_dragon(p: Dictionary) -> int:
	var best := -1
	for id in p["book"][Data.CREATURE]:
		var options: Array = Data.CARDS[id].get("forms", [id])
		for f in options:
			if Data.has_type(f, "Dragon") and (best < 0 or Data.CARDS[f]["cost"] > Data.CARDS[best]["cost"]):
				best = f
	return best


## True if card id is locked for player i by one of the enemy's Thoughtseizes on its podiums.
func _seized(i: int, id: int) -> bool:
	if id < 0:
		return false
	for e in s["players"][1 - i]["ench"]:
		if Data.CARDS[e[0]]["fx"] == Data.FX_THOUGHTSEIZE and e[2] == id and not ench_off(1 - i, e):
			return true
	return false


## Sower of Temptation c takes the closest enemy creature for as long as it's in play: like Control
## Magic, it re-forms at the mirror of its portal on our half. They're linked ("stolen" / "sower").
func _sower(i: int, p: Dictionary, c: Dictionary) -> void:
	var t := _nearest_creature(p["x"], p["y"], 1 - i, 1 << 40, true, -1, false, true)
	if t.is_empty():
		return
	t["own"] = i
	t["town"] = -1
	t["px"] = Data.ARENA_W * ONE - t["px"]
	t["tgt"] = -1
	t["sower"] = c["id"]
	c["stolen"] = t["id"]
	_fx(t["x"], t["y"], FX_WAVE, Data.BLUE)
	_vanish(t)


## Sower of Temptation c is gone: the creature it took goes back to its owner.
func _sower_release(c: Dictionary) -> void:
	var t := find_creature(c.get("stolen", -1))
	if t.is_empty() or t["st"] == CR_DEAD or t.get("sower", -1) != c["id"]:
		return
	t["own"] = 1 - int(t["own"])
	t["px"] = Data.ARENA_W * ONE - t["px"]
	t["tgt"] = -1
	t.erase("sower")
	_vanish(t)


## Cascade (Bloodbraid Elf): a random card from p's spell book costing less than `under` (for a
## two-way card, its biggest version under that) is cast for free along with it.
func _cascade(i: int, p: Dictionary, under: int, from_id: int) -> void:
	var pool := []
	for cat in 3:
		for id in p["book"][cat]:
			var pick := -1
			var options: Array = Data.CARDS[id].get("forms", [id])
			for f in options:
				if Data.CARDS[f]["cost"] < under:
					pick = f
			if pick < 0 or pick == from_id:
				continue
			if Data.CARDS[pick]["k"] == Data.CREATURE and creatures_toward_cap(i) >= max_creatures():
				continue
			pool.append(pick)
	if pool.is_empty():
		return
	var cid: int = pool[FMath.hash2(s["frame"], 3131 + i) % pool.size()]
	p["cast_up"] = false
	p["cast_x"] = 0
	p["cast_maxed"] = false
	var was := _sorcery_now
	_sorcery_now = Data.CARDS[cid]["k"] == Data.SORCERY
	_resolve(i, p, cid)
	_sorcery_now = was
	if Data.CARDS[cid]["k"] == Data.SORCERY:
		p["graveyard"].append(cid)


## True if player i has a Loxodon Hierarch in play.
func _hierarch_out(i: int) -> bool:
	for o in s["cr"]:
		if o["own"] == i and o["st"] != CR_DEAD and Data.CARDS[o["card"]]["fx"] == Data.FX_HIERARCH:
			return true
	return false


## True if c's owner has a leader (Ezuri, Invading King) in play whose tribe c is (other than c itself).
func _leader_out(c: Dictionary) -> bool:
	for o in s["cr"]:
		if o != c and o["own"] == c["own"] and _alive(o) and Data.CARDS[o["card"]]["fx"] == Data.FX_RENEGADE \
				and Data.has_type(c["card"], Data.tribe(o["card"])):
			return true
	return false


## Krovikan Vampire killed c: it counts as a body for its owner, then comes back whole on the
## Vampire's side for good, re-forming at the mirror of its old portal (like Control Magic) as if
## just cast.
func _krovikan_raise(v: Dictionary) -> void:
	# Krovikan Vampire v respawns: every creature it killed since comes into play for v's owner, cast
	# for free at that creature's own portal (where its owner summoned it), off its owner's
	# graveyard. Linked by "krov" (the vampire's id): when the vampire dies, so does it.
	var takes: Array = v.get("krov_take", [])
	v["krov_take"] = []
	for tk in takes:
		var owner: Dictionary = s["players"][tk[3]]
		var j: int = owner["graveyard"].rfind(tk[0])
		if j >= 0:
			owner["graveyard"].remove_at(j)
		var face: int = 0 if v["own"] == 0 else 128
		_spawn_creature(tk[0], v["own"], tk[1], tk[2], face, tk[2])
		var c: Dictionary = s["cr"].back()
		c["x"] = tk[1]
		c["y"] = tk[2]
		c["px"] = tk[1]
		c["py"] = tk[2]
		c["hx"] = tk[1]
		c["hy"] = tk[2]
		c["krov"] = v["id"]
		_fx(c["x"], c["y"], FX_DRAIN, Data.BLACK)


## Krovikan Vampire v has died or left play: every creature it took dies too (no regenerating).
func _krovikan_release(v: Dictionary) -> void:
	for o in s["cr"].duplicate():
		if o != v and o["st"] != CR_DEAD and o.get("krov", -1) == v["id"]:
			o.erase("krov")
			_kill_creature(o, -1, false)


func _remove_creature(c: Dictionary) -> void:
	if Data.CARDS[c["card"]]["fx"] == Data.FX_SOWER:
		_sower_release(c)
	if Data.CARDS[c["card"]]["fx"] == Data.FX_KROVIKAN:
		_krovikan_release(c)
	s["cr"].erase(c)


## After a fight: dematerialize, then form again at the portal.
## Creature c respawns now (Forced Return, Unsummon, Cowardice): whatever was fighting it lets go,
## and it vanishes and re-forms at its portal without its until-it-respawns buffs.
func _force_respawn(c: Dictionary) -> void:
	for f in s["cr"]:
		if f["tgt"] == c["id"] or f["foe"] == c["id"]:
			f["tgt"] = -1
			f["foe"] = -1
			if f["st"] in [CR_FIGHT, CR_ATTACK]:
				f["st"] = CR_MOVE
				f["st_t"] = 0
	c["tgt"] = -1
	c["foe"] = -1
	_vanish(c)


func _vanish(c: Dictionary) -> void:
	c["st"] = CR_VANISH
	c["st_t"] = 0
	c["chase"] = false
	_fx(c["x"], c["y"], FX_VANISH, Data.CARDS[c["card"]]["c"])
	if Data.CARDS[c["card"]].has("end"):
		_duelyst_effects(c["own"], c, Data.CARDS[c["card"]]["end"])  # Duelyst: "at the end of your turn".


func _tick_creature(c: Dictionary) -> void:
	if c.has("egg_of") and _alive(c) and s["frame"] >= int(c["egg_t"]):
		_hatch(c)
	var cd: Dictionary = Data.CARDS[c["card"]]
	c["st_t"] += 1
	if c["st"] == CR_DEAD:
		if _will_return(c) and c["st_t"] >= Data.RETURN_DELAY:
			# Drudge Skeletons: back from the dead, at the portal.
			c["returned"] = true
			c["dmg"] = 0
			c["x"] = c["px"]
			c["y"] = c["py"]
			c["st"] = CR_FORM
			c["st_t"] = 0
			c["form"] = Data.REFORM_FRAMES
			_fx(c["x"], c["y"], FX_SUMMON, cd["c"])
		return
	if c["grow"] > 0:
		c["grow"] -= 1
		if c["grow"] == 0 and c["dmg"] >= _toughness(c):
			_kill_creature(c, -1)
			return
	if c["dmg"] >= _toughness(c):
		_kill_creature(c, -1)  # Its Crusade / Bad Moon was dispelled with too much damage on it.
		return
	if c["frozen"] > 0:
		c["frozen"] -= 1
		return
	if s["phase"] != PH_FIGHT:
		return
	if cd["fx"] == Data.FX_HARBINGER and _alive(c):
		c["elf_t"] += 1
		if c["elf_t"] >= cd["v"]:
			# Harbinger of Night: every creature (itself too) gets a permanent -1/-1.
			c["elf_t"] = 0
			_fx(c["x"], c["y"], FX_WAVE, Data.BLACK)
			for o in s["cr"]:
				if not _alive(o):
					continue
				o["p"] -= 1
				o["t"] -= 1
				_fx(o["x"], o["y"], FX_DRAIN, Data.BLACK)
				if o["dmg"] >= _toughness(o):
					_kill_creature(o, -1, false)
	if cd["fx"] == Data.FX_MANA_ELF:
		c["elf_t"] += 1
		if c["elf_t"] >= cd["v"]:
			c["elf_t"] = 0
			_drop_mana_shards(c, Data.GREEN, 1)
	elif cd["fx"] == Data.FX_ELF_MANA:
		c["elf_t"] += 1
		if c["elf_t"] >= cd["v"]:
			c["elf_t"] = 0
			# Priestess of Titania / Foreman Craftsman: a shard per creature of its tribe of ours that isn't one of them (two Priestesses alone
			# give nothing).
			var elves := 0
			for o in s["cr"]:
				if o["own"] == c["own"] and o["st"] != CR_DEAD and Data.has_type(o["card"], Data.tribe(c["card"])) 						and Data.CARDS[o["card"]]["fx"] != Data.FX_ELF_MANA:
					elves += 1
			if elves > 0:
				_drop_mana_shards(c, cd["c"], elves)
	if int(c.get("stagger", 0)) > 0:
		c["stagger"] -= 1
		if c["st"] in [CR_MOVE, CR_ATTACK]:
			c["st_t"] -= 1  # Hit by a spell: it stands there reacting (a swing waits where it was).
			return
	var spd := _speed(c)
	match c["st"]:
		CR_FORM:
			if c["st_t"] >= c["form"]:
				c["st"] = CR_MOVE
				c["st_t"] = 0
		CR_VANISH:
			if c["st_t"] >= Data.VANISH_FRAMES and ((cd.get("dies_on_respawn", false) and not c.get("keep", false)) \
					or (cd.get("token", false) and Data.rules_mode(s["mode"]) == Data.MODE_SOUTH)):
				# Woodland Druid, and every token in Plus South: it doesn't come back, it dies.
				_kill_creature(c, -1, false)
				return
			if c["st_t"] >= Data.VANISH_FRAMES:
				c["x"] = c["px"]
				c["y"] = c["py"]
				c["hx"] = c["px"]
				c["hy"] = c["py"]
				c["tgt"] = -1
				c["st"] = CR_FORM
				c["st_t"] = 0
				_clear_until_respawn(c)
				c["form"] = 1 if has_enchantment(c["own"], Data.FX_CROSSROADS) else Data.REFORM_FRAMES
				if cd["fx"] == Data.FX_KROVIKAN:
					_krovikan_raise(c)  # What it killed comes back for us now.
				_fx(c["x"], c["y"], FX_SUMMON, cd["c"])
				_respawn_grow(c)
				_respawn_bolts(c)
				if int(cd.get("backstab", 0)) + int(c.get("pbs", 0)) > 0:
					c["ambush"] = true  # Backstab: its first blow after re-forming.
				if c.get("kin_to", -1) >= 0:
					# Thumping Wave: it comes back as a 3/3 Kin.
					c["card"] = c["kin_to"]
					c.erase("kin_to")
					c["p"] = Data.CARDS[c["card"]]["p"]
					c["t"] = Data.CARDS[c["card"]]["t"]
					c["pp"] = 0
					c["pt"] = 0
					c["dmg"] = 0
				elif cd.has("start"):
					_duelyst_effects(c["own"], c, cd["start"])  # Duelyst: "at the start of your turn".
		CR_MOVE:
			if role_of(c) != Data.ATTACKER:
				_tick_holder(c, cd, spd)
				if _alive(c):
					_clamp_pos(c, _radius(c) / ONE)
				return
			if int(c.get("frenzy_tgt", -1)) >= 0:
				var ft := find_creature(c["frenzy_tgt"])
				if ft.is_empty() or not _alive(ft):
					c["frenzy_tgt"] = -1
					_vanish(c)  # Frenzy: its backliner is gone, so it respawns.
					return
			_retarget(c)
			var t := _target_pos(c)
			if t.is_empty():
				return
			var reach := _reach(c, t[2])
			if c["tgt"] < 0:
				reach = maxi(reach, leap_range(c))
			var d2 := FMath.dist2(c["x"], c["y"], t[0], t[1])
			c["face"] = FMath.turn_toward(c["face"], FMath.angle_of(t[0] - c["x"], t[1] - c["y"]), 12)
			if d2 > reach * reach:
				var u := FMath.unit(t[0] - c["x"], t[1] - c["y"])
				c["x"] += u[0] * spd / TRIG
				c["y"] += u[1] * spd / TRIG
			elif c["tgt"] >= 0 and cd["fx"] != Data.FX_RANGED:
				var o := find_creature(c["tgt"])
				# A provoker fights one at a time: the rest wait round it for their turn.
				if not (has_kw(o, Data.KW_PROVOKE) and o["st"] == CR_FIGHT and o["foe"] != c["id"]):
					_engage(c, o)
			else:
				c["st"] = CR_ATTACK
				c["st_t"] = 0
		CR_FIGHT:
			_tick_fight(c, cd)
		CR_ATTACK:
			var t := _target_pos(c)
			if t.is_empty():
				c["st"] = CR_MOVE
				c["st_t"] = 0
				return
			c["face"] = FMath.turn_toward(c["face"], FMath.angle_of(t[0] - c["x"], t[1] - c["y"]), 12)
			var windup: int = Data.FIRST_STRIKE_WINDUP if has_kw(c, Data.KW_FIRST_STRIKE) else Data.WINDUP
			# Going for a wizard: it leaps at them, homing in, so backing away doesn't escape the blow
			# (a block or a dodge still can).
			var leap: bool = c["tgt"] < 0 and cd["fx"] != Data.FX_RANGED
			if leap and c["st_t"] <= windup:
				var touch: int = _radius(c) + t[2]
				var d := FMath.isqrt(FMath.dist2(c["x"], c["y"], t[0], t[1]))
				if d > touch:
					var u := FMath.unit(t[0] - c["x"], t[1] - c["y"])
					var step := mini(Data.LEAP_SPEED, d - touch)
					c["x"] += u[0] * step / TRIG
					c["y"] += u[1] * step / TRIG
			if c["st_t"] == windup:
				var reach := _reach(c, t[2]) + 24 * ONE
				if not leap and FMath.dist2(c["x"], c["y"], t[0], t[1]) > reach * reach:
					# It got away: go after it again.
					c["st"] = CR_MOVE
					c["st_t"] = 0
					return
				if cd["fx"] == Data.FX_RANGED:
					var a: int = c["face"]
					s["shots"].append({
						"x": c["x"], "y": c["y"],
						"vx": FMath.cos_a(a) * Data.PING_SPEED / TRIG, "vy": FMath.sin_a(a) * Data.PING_SPEED / TRIG,
						"own": c["own"], "kind": SHOT_PING, "dmg": _dealt(c, _power(c)), "age": 0, "src": c["id"],
						"speed": Data.PING_SPEED, "tgt": c["tgt"],
					})
				else:
					_creature_strike(c, t)
			# Every role respawns the same way after a fight: dematerialize, re-form at the portal.
			# Damage stays on it (a 1/2 that took 1 comes back as 1/1).
			if c["st_t"] >= windup + Data.ATTACK_CYCLE - Data.WINDUP and c["st"] == CR_ATTACK:
				_vanish(c)
	if _alive(c):
		_clamp_pos(c, _radius(c) / ONE)


## Two creatures meet: both are locked in rounds of combat. Fights are one-on-one: a creature
## already fighting something else can't be engaged (c looks for another target).
func _engage(c: Dictionary, o: Dictionary) -> void:
	if o.is_empty():
		return
	if _busy(o, c):
		c["tgt"] = -1  # It's already fighting something else: find another target.
		return
	c["st"] = CR_FIGHT
	c["st_t"] = 0
	c["foe"] = o["id"]
	_archers(c, o)
	if o["st"] in [CR_MOVE, CR_ATTACK, CR_FORM]:
		o["st"] = CR_FIGHT
		o["st_t"] = 0
		o["foe"] = c["id"]
		o["tgt"] = c["id"]
		_archers(o, c)
	for f in [c, o]:
		if f.get("deathmark", false) and _alive(f):
			_kill_creature(f, -1, false)  # Deathmark: destroyed the moment it fights.
			continue
		if f.has("gfight") and _alive(f):
			_duelyst_effects(f["own"], f, f["gfight"])
		if Data.CARDS[f["card"]].has("on_fight") and _alive(f):
			_duelyst_effects(f["own"], f, Data.CARDS[f["card"]]["on_fight"])  # Frostiva, Bonechill Barrier.


## Elven Archers fighting a flyer: +v/+0 until it respawns (once per fight).
func _archers(c: Dictionary, foe: Dictionary) -> void:
	var cd: Dictionary = Data.CARDS[c["card"]]
	if cd["fx"] != Data.FX_ARCHERS or not _flies(foe) or c.get("archer_up", -1) == foe["id"]:
		return
	c["archer_up"] = foe["id"]
	c["tpow"] = c.get("tpow", 0) + cd["v"]
	_fx(c["x"], c["y"], FX_HEAL, Data.GREEN)


## A round every ROUND_FRAMES, its damage at the end, until one of the pair dies; the survivor then
## respawns at its portal (keeping its damage). A pair locked on each other trade blows at the
## same moment (the lower id runs the round for both), so a 2/2 and a 1/5 hit each other together.
func _tick_fight(c: Dictionary, cd: Dictionary) -> void:
	var o := find_creature(c["foe"])
	if o.is_empty() or not _alive(o):
		_vanish(c)
		return
	c["face"] = FMath.turn_toward(c["face"], FMath.angle_of(o["x"] - c["x"], o["y"] - c["y"]), 12)
	# Damage lands at the end of each round.
	if c["st_t"] == 0 or c["st_t"] % Data.ROUND_FRAMES != 0:
		return
	var mutual: bool = o["st"] == CR_FIGHT and o["foe"] == c["id"]
	if mutual and o["id"] < c["id"]:
		return  # o runs this round for both of us.
	var cid: int = c["id"]
	var oid: int = o["id"]
	_fight_round(c, o, mutual)
	# Beaten: dead, or regenerated back to its portal (a new id).
	var c_out: bool = not _alive(c) or c["id"] != cid
	var o_out: bool = not _alive(o) or o["id"] != oid
	if not c_out and o_out:
		_won_fight(c)
	elif mutual and not o_out and c_out:
		_won_fight(o)


## The survivor of a fight respawns at its portal; but an attacker with trample that killed its
## foe doesn't: it keeps going for the enemy wizard and respawns after it hits them.
func _won_fight(c: Dictionary) -> void:
	if int(Data.CARDS[c["card"]].get("rampage", 0)) > 0:
		# Rampage (Sleet Dasher): no respawn, on to the next enemy (keeping its damage).
		c["tgt"] = -1
		c["foe"] = -1
		c["st"] = CR_MOVE
		c["st_t"] = 0
		return
	if has_kw(c, Data.KW_TRAMPLE) and role_of(c) == Data.ATTACKER:
		c["chase"] = true
		c["tgt"] = -1
		c["foe"] = -1
		c["st"] = CR_MOVE
		c["st_t"] = 0
		return
	_vanish(c)


## One round: a strikes b (and b strikes a back if they're fighting each other), in two steps:
## first strike (first strikers and double strikers), then normal (everyone without first strike,
## and double strikers again). Blows in the same step land together.
func _fight_round(a: Dictionary, b: Dictionary, mutual: bool) -> void:
	var sa := _strike_steps(a)
	var sb := _strike_steps(b) if mutual else [false, false]
	var aid: int = a["id"]
	var bid: int = b["id"]
	for step in 2:
		if not (_alive(a) and _alive(b)) or a["id"] != aid or b["id"] != bid:
			return
		var ha: bool = sa[step]
		var hb: bool = sb[step]
		if not ha and not hb:
			continue
		var left_b: int = _toughness(b) - b["dmg"]
		var left_a: int = _toughness(a) - a["dmg"]
		var to_b := _shielded(b, _dealt(a, (_power(a) + _backstab(a, b)) * _vs_stunned(a, b))) if ha else 0
		var to_a := _shielded(a, _dealt(b, (_power(b) + _backstab(b, a)) * _vs_stunned(b, a))) if hb else 0
		if ha:
			a["ambush"] = false  # Backstab: only the first blow.
		if hb:
			b["ambush"] = false
		b["dmg"] += to_b
		a["dmg"] += to_a
		if ha:
			_fx(b["x"], b["y"], FX_HIT, -1)
		if hb:
			_fx(a["x"], a["y"], FX_HIT, -1)
		_after_blow(a, b, to_b, left_b)
		_after_blow(b, a, to_a, left_a)
		# Tephraderm hits back with what it took, in the same moment.
		if to_b > 0 and Data.CARDS[b["card"]]["fx"] == Data.FX_REFLECT:
			a["dmg"] += _shielded(a, _dealt(b, to_b))
		if to_a > 0 and Data.CARDS[a["card"]]["fx"] == Data.FX_REFLECT:
			b["dmg"] += _shielded(b, _dealt(a, to_a))
		var b_dies: bool = b["dmg"] >= _toughness(b) or (to_b > 0 and has_kw(a, Data.KW_DEATHTOUCH))
		var a_dies: bool = a["dmg"] >= _toughness(a) or (to_a > 0 and has_kw(b, Data.KW_DEATHTOUCH))
		if b_dies:
			_kill_creature(b, a["id"])
		if a_dies:
			_kill_creature(a, b["id"])
		if ha and not a_dies:
			_prosperity_shards(a, b)
		if hb and not b_dies:
			_prosperity_shards(b, a)
		_fight_hurt(b, to_b)
		_fight_hurt(a, to_a)


## King of Prosperity struck this round: shards behind him (away from foe), one per health left.
func _prosperity_shards(c: Dictionary, foe: Dictionary) -> void:
	if Data.CARDS[c["card"]]["fx"] != Data.FX_KING_PROSPERITY or not _alive(c) or Data.CARDS[c["card"]].get("no_shards", false):
		return  # (High King of Prosperity has lifelink instead.)
	var n: int = _toughness(c) - c["dmg"]
	var u := FMath.unit(c["x"] - foe["x"], c["y"] - foe["y"])
	if u[0] == 0 and u[1] == 0:
		u = [(-1 if c["own"] == 0 else 1) * TRIG, 0]
	for k in n:
		var back: int = 30 + (k / 3) * 10
		var side: int = (k % 3 - 1) * 14
		var x: int = c["x"] / ONE + (u[0] * back - u[1] * side) / TRIG
		var y: int = c["y"] / ONE + (u[1] * back + u[0] * side) / TRIG
		x = clampi(x, 12, Data.ARENA_W - 12)
		y = clampi(y, 12, Data.ARENA_H - 12)
		s["shards"].append([x * ONE, y * ONE, Data.COLORLESS, Data.SHARD_LIFE, 1])
	if n > 0:
		_fx(c["x"], c["y"], FX_MANA, Data.GREEN)


## [strikes in the first-strike step, strikes in the normal step].
func _strike_steps(c: Dictionary) -> Array:
	var fs := has_kw(c, Data.KW_FIRST_STRIKE)
	var ds := has_kw(c, Data.KW_DOUBLE_STRIKE)
	return [fs or ds, not fs or ds]


## After src dealt `dealt` to dst: lifesteal heals src's owner for it.
func _after_blow(src: Dictionary, _dst: Dictionary, dealt: int, _left: int) -> void:
	_lifesteal(src, dealt)


## Defenders and backliners: back to their spot if they're off it (pushed, or a backliner still
## walking back), else strike whatever is in reach (across the court for ranged backliners).
func _tick_holder(c: Dictionary, cd: Dictionary, spd: int) -> void:
	var slack := Data.HOME_SLACK * ONE
	# Its spot: the portal, or wherever a wizard's punch last pushed it ("hx" / "hy") until it
	# re-forms.
	var hx: int = c.get("hx", c["px"])
	var hy: int = c.get("hy", c["py"])
	if FMath.dist2(c["x"], c["y"], hx, hy) > slack * slack:
		var u := FMath.unit(hx - c["x"], hy - c["y"])
		var d := FMath.isqrt(FMath.dist2(c["x"], c["y"], hx, hy))
		spd = mini(spd, d)
		c["x"] += u[0] * spd / TRIG
		c["y"] += u[1] * spd / TRIG
		c["face"] = FMath.turn_toward(c["face"], FMath.angle_of(u[0], u[1]), 12)
		return
	if c.has("egg_of"):
		return  # An Egg never starts a fight: it sits there until it hatches (it can still be attacked).
	var w: Dictionary = s["players"][1 - int(c["own"])]
	var ranged: bool = cd["fx"] == Data.FX_RANGED
	var best := -1
	var best_d := 0
	for o in s["cr"]:
		if o["own"] == c["own"] or not _alive(o) or not _can_fight(c, o):
			continue
		var reach := Data.BACKLINE_RANGE * ONE if ranged else _radius(c) + _radius(o) + Data.GUARD_REACH * ONE
		var d2 := FMath.dist2(c["x"], c["y"], o["x"], o["y"])
		if d2 <= reach * reach and (best < 0 or d2 < best_d):
			best = o["id"]
			best_d = d2
	var target_wizard := false
	if best < 0 and w["st"] != ST_DEAD and _aura_count(1 - int(c["own"]), "guard_gen") <= 0:
		var reach := Data.BACKLINE_RANGE * ONE if ranged else leap_range(c)
		target_wizard = FMath.dist2(c["x"], c["y"], w["x"], w["y"]) <= reach * reach
	if best >= 0 and not ranged:
		c["tgt"] = best
		_engage(c, find_creature(best))
		return
	if best >= 0 or target_wizard:
		c["tgt"] = best
		c["st"] = CR_ATTACK
		c["st_t"] = 0
		return
	# Nothing to do: face the enemy's side of the court.
	c["face"] = FMath.turn_toward(c["face"], 0 if c["own"] == 0 else 128, 6)


func _creature_strike(c: Dictionary, t: Array) -> void:
	var dmg := _dealt(c, _power(c))
	if c["tgt"] < 0:
		dmg += _backstab(c, s["players"][1 - int(c["own"])])  # Its first blow, from the back line.
	c["ambush"] = false
	if has_kw(c, Data.KW_DOUBLE_STRIKE):
		dmg *= 2
	if c["tgt"] < 0:
		var w := 1 - int(c["own"])
		# The wizard's Circle of Protection takes some away.
		dmg = maxi(dmg - ench_amount(w, Data.FX_PROTECTION), 0)
		if dmg == 0:
			_fx(s["players"][w]["x"], s["players"][w]["y"], FX_BLOCK, Data.WHITE)
			return
		var before: int = s["players"][w]["life"]
		# Against aura the creature's base power counts double.
		# Plus South+ (the user's rule, 2026-11-27): a dodge can't slip a creature's blow (a guard still can).
		var no_slip: bool = s["mode"] == Data.MODE_SOUTH_PLUS
		var landed := hurt_wizard(w, dmg, c["x"], c["y"], true, no_slip, clampi(c["p"], 0, dmg), c["id"])
		var lost: int = before - s["players"][w]["life"]
		_lifesteal(c, lost)
		_no_mercy(w, c, lost)
		var renown: int = Data.CARDS[c["card"]].get("renown", 0)
		if lost > 0 and renown > 0 and not c.get("renowned", false):
			# Renown: the first hit on the wizard makes it permanently bigger, once.
			c["renowned"] = true
			c["p"] += renown
			c["t"] += renown
			_fx(c["x"], c["y"], FX_HEAL, Data.CARDS[c["card"]]["c"])
		if lost > 0 and Data.CARDS[c["card"]]["fx"] == Data.FX_HIVE:
			_hive_tokens(c, lost)
		if landed and Data.CARDS[c["card"]]["fx"] == Data.FX_DRAIN_MANA and s["players"][w]["hurt"] == 12:
			_drain_one_mana(s["players"][w])
		if lost > 0 and Data.CARDS[c["card"]]["fx"] == Data.FX_CALAMITY:
			_destroy_land(s["players"][w])
		return
	var o := find_creature(c["tgt"])
	if not o.is_empty():
		_lifesteal(c, hurt_creature(o, dmg, c["id"]))


## Jund Charm, in order: a random creature card from player i's spell book (a multi-spell's biggest
## form) comes into play with +5/+5 for good ("perm": kept through respawns); v damage to the closest
## enemy; the enemy's most expensive creature or enchantment (not equipment) is destroyed; 2 damage
## to every creature; and the enemy's graveyard goes to their Remembrance pile.
func _jund_charm(i: int, p: Dictionary, o: Dictionary, v: int) -> void:
	var pool := []
	for id in p["book"][Data.CREATURE]:
		var f: int = Data.CARDS[id].get("forms", [id])[-1]
		if (Data.CARDS[f].get("unique", false) or Data.CARDS[f].get("legend", false)) and _legend_anywhere(f):
			continue
		pool.append(f)
	if not pool.is_empty() and creatures_toward_cap(i) < max_creatures():
		var cid: int = pool[FMath.hash2(s["frame"], 8181 + i) % pool.size()]
		var n0: int = s["cr"].size()
		p["cast_up"] = false
		p["cast_x"] = 0
		p["cast_maxed"] = false
		_resolve(i, p, cid)
		if s["cr"].size() > n0:
			var c: Dictionary = s["cr"][n0]
			c["perm"] = c.get("perm", 0) + 5
	_engulf(i, p["x"], p["y"], v + ember(), Data.T_ENEMY | Data.T_CLOSEST)
	# The enemy's most expensive creature or enchantment (a creature on a tie).
	var best_cost := -1
	var best_c := {}
	var best_e := -1
	for c in s["cr"]:
		if c["own"] != i and _alive(c) and int(Data.CARDS[c["card"]]["cost"]) > best_cost:
			best_cost = Data.CARDS[c["card"]]["cost"]
			best_c = c
	for j in o["ench"].size():
		var eid: int = o["ench"][j][0]
		if not Data.is_equipment(eid) and int(Data.CARDS[eid]["cost"]) > best_cost:
			best_cost = Data.CARDS[eid]["cost"]
			best_e = j
	if best_e >= 0:
		_fx(o["x"], o["y"], FX_WAVE, Data.RED)
		_dispel(1 - i, best_e)
	elif not best_c.is_empty():
		_fx(best_c["x"], best_c["y"], FX_DRAIN, Data.BLACK)
		_kill_creature(best_c, -1, false)
	_fx(p["x"], p["y"], FX_BOOM, Data.RED)
	for c in s["cr"].duplicate():
		if _alive(c):
			hurt_creature(c, 2, -1, i)
	# Their graveyard is removed.
	o["remembrance"].append_array(o["graveyard"])
	o["graveyard"].clear()


## The index of p's newest enchantment that isn't an artifact (Disenchant, Esper Charm), or -1.
static func _newest_non_artifact(p: Dictionary) -> int:
	for j in range(p["ench"].size() - 1, -1, -1):
		if not Data.is_artifact(p["ench"][j][0]):
			return j
	return -1


## Esper Charm: every gold creature and enchantment in player i's graveyard comes off it and into
## play again, oldest first (creatures only while there's room under the creature limit).
func _esper_return(i: int, p: Dictionary) -> void:
	var back := []
	for id in p["graveyard"]:
		var cd: Dictionary = Data.CARDS[id]
		if cd.has("pay") and cd["k"] in [Data.CREATURE, Data.ENCHANTMENT]:
			back.append(id)
	for id in back:
		if Data.CARDS[id]["k"] == Data.CREATURE and creatures_toward_cap(i) >= max_creatures():
			continue  # No room: it stays in the graveyard.
		p["graveyard"].erase(id)
		p["cast_up"] = false
		p["cast_x"] = 0
		p["cast_maxed"] = false
		_resolve(i, p, id)


## Deus of Calamity: one of wizard q's mana crystals is destroyed (their biggest line loses 1 of its
## maximum, and any mana over the new maximum).
func _destroy_land(q: Dictionary) -> void:
	var best := -1
	for k in q["max_mana"].size():
		if q["max_mana"][k] > 0 and (best < 0 or q["max_mana"][k] > q["max_mana"][best]):
			best = k
	if best < 0:
		return
	q["max_mana"][best] -= 1
	q["mana"][best] = mini(q["mana"][best], q["max_mana"][best])
	_fx(q["x"], q["y"], FX_BURN, q["lines"][best])


## Demigod of Revenge (card id) was just cast by player i: if one is in their graveyard, it comes
## off it and into play too, next to the new one (only one; not while at the creature limit). That
## one is "revenged": if it dies again it goes to the Remembrance pile.
func _revenge(i: int, p: Dictionary, id: int) -> void:
	var j: int = p["graveyard"].rfind(id)
	if j < 0 or creatures_toward_cap(i) >= max_creatures():
		return
	p["graveyard"].remove_at(j)
	var first: Dictionary = s["cr"].back()
	_spawn_creature(id, i, first["x"], first["y"] + 50 * ONE, p["face"], p["y"])
	var c: Dictionary = s["cr"].back()
	c["revenged"] = true
	_fx(c["x"], c["y"], FX_DRAIN, Data.BLACK)


## Duelyst Opening Gambit / Dying Wish effects (data/duelyst_cards.json, tools/duelyst_effects.py)
## for player i, centred on creature c (just summoned, or just died). "Nearby" is NEAR_RANGE of c;
## "this turn" lasts until the creature respawns; Duelyst's General is the wizard. Effects on one
## nearby creature take the closest one anywhere; "around it" effects reach NEAR_RANGE.
## Where this effect list's "area" targets centre (the enemy creature closest to it when first asked).
var _area: Array = []


func _duelyst_effects(i: int, c: Dictionary, effects: Array) -> void:
	var saved_area := _area
	_area = []
	_duelyst_run(i, c, effects)
	_area = saved_area


func _duelyst_run(i: int, c: Dictionary, effects: Array) -> void:
	for k in effects.size():
		var e: Dictionary = effects[k]
		var n: int = int(e.get("n", 0))
		if e.has("egg_n") and s["cr"].any(func(o): return o["own"] == i and _alive(o) and o.has("egg_of")):
			n = int(e["egg_n"])  # Lava Lance: more with an Egg of ours in play.
		if e.has("heal_n") and s["frame"] - int(s.get("heal_at", -9999)) < Data.WIZ_TURN:
			n = int(e["heal_n"])  # Lucent Beam: more if anything was healed lately.
		if e.get("zeal", false) and not zealous(c):
			continue  # A Zeal effect: only near its general.
		if _dspell and str(e.get("do", "")) == "dmg":
			n += ench_field(i, "spell_dmg") + (2 if s["frame"] < int(s["players"][i].get("gates_until", 0)) else 0)
		match str(e.get("do", "")):
			"dmg":
				for t in _duelyst_targets(i, c, str(e.get("who", "")), e, k):
					if t.has("card"):
						hurt_creature(t, n, -1, i)
					else:
						hurt_wizard(s["players"].find(t), n, c["x"], c["y"], false, true)
			"heal":
				for t in _duelyst_targets(i, c, str(e.get("who", "")), e, k):
					if not t.has("card") and t["st"] != ST_DEAD:
						_gain_life(t, n)
						_fx(t["x"], t["y"], FX_HEAL, -1)
						_healed()
			"drain":
				var o: Dictionary = s["players"][1 - i]
				if o["st"] != ST_DEAD:
					_lose_life(o, n)
					_gain_life(s["players"][i], n)
					_fx(o["x"], o["y"], FX_DRAIN, Data.BLACK)
			"buff":
				for t in _duelyst_targets(i, c, str(e.get("who", "")), e, k):
					# For good. Effulgent Infusion: as much attack as our punch.
					var bp: int = punch_damage(i) if e.get("p_punch", false) else int(e.get("p", 0))
					var bt: int = int(e.get("t", 0))
					if e.has("per_tribe"):
						# Vespyrian Might: +N/+N for each of ours of its tribe.
						var cnt: int = s["cr"].filter(func(o): return o["own"] == i and _alive(o) and Data.has_type(o["card"], str(e["tribe"]))).size()
						bp = int(e["per_tribe"]) * cnt
						bt = bp
					if e.get("p_tough", false):
						bp = _toughness(t)  # Divine Bond: as much attack as its health.
					if e.get("keep", false):
						t["keep"] = true  # Dunecaster: a Wind Dervish that stays.
					if e.has("tribe_t") and Data.has_type(t["card"], str(e["tribe_t"][0])):
						bt += int(e["tribe_t"][1])  # Frostfire: more for a Vespyr.
					t["pp"] = t.get("pp", 0) + bp
					t["pt"] = t.get("pt", 0) + bt - int(e.get("t", 0))
					t["pt"] = t.get("pt", 0) + int(e.get("t", 0))
					_fx(t["x"], t["y"], FX_HEAL, Data.CARDS[t["card"]]["c"])
					if t["dmg"] >= _toughness(t):
						_kill_creature(t, -1)
			"tpow":
				for t in _duelyst_targets(i, c, str(e.get("who", "")), e, k):
					t["tpow"] = t.get("tpow", 0) + n  # Until it respawns ("this turn").
					_fx(t["x"], t["y"], FX_HEAL if n > 0 else FX_DRAIN, Data.CARDS[t["card"]]["c"])
			"destroy":
				for t in _duelyst_targets(i, c, str(e.get("who", "")), e, k):
					_fx(t["x"], t["y"], FX_DRAIN, Data.BLACK)
					_kill_creature(t, -1, false)
			"stun":
				for t in _duelyst_targets(i, c, str(e.get("who", "")), e, k):
					t["frozen"] = maxi(t["frozen"], Data.FREEZE_CREATURES)
			"steal":
				for t in _duelyst_targets(i, c, str(e.get("who", "")), e, k):
					# Taken for good: it re-forms at the mirror of its portal on our half.
					t["own"] = i
					t["town"] = -1
					s["last_steal"] = t["id"]
					t["px"] = Data.ARENA_W * ONE - t["px"]
					t["tgt"] = -1
					_fx(t["x"], t["y"], FX_WAVE, Data.BLACK)
					_vanish(t)
			"cast_free":
				# "Put it into your action bar": here it goes off for free right away.
				if int(e.get("card", -1)) >= 0 and _free_casts < 4:
					_free_casts += 1
					_duelyst_spell(i, s["players"][i], int(e["card"]))
					_free_casts -= 1
			"cast_random":
				var ids: Array = e.get("ids", [])
				if not ids.is_empty() and _free_casts < 4:
					_free_casts += 1
					_duelyst_spell(i, s["players"][i], ids[FMath.hash2(s["frame"] + k, 5501 + int(c.get("id", 0))) % ids.size()])
					_free_casts -= 1
			"behind_wiz":
				for t in _duelyst_targets(i, c, str(e.get("who", "")), e, k):
					var w: Dictionary = s["players"][i]
					_fx(t["x"], t["y"], FX_VANISH, Data.CARDS[t["card"]]["c"])
					t["x"] = w["x"] + (-50 if i == 0 else 50) * ONE
					t["y"] = w["y"]
					_clamp_pos(t, _radius(t) / ONE)
					t["hx"] = t["x"]
					t["hy"] = t["y"]
					t["tgt"] = -1
			"to_foe":
				for t in _duelyst_targets(i, c, str(e.get("who", "")), e, k):
					_to_foe(i, t)
			"swap_pos":
				var a: Array = _duelyst_targets(i, c, "near_friend", {"not_egg": true}, k)
				var b: Array = _duelyst_targets(i, c, "near_enemy", {}, k)
				if not a.is_empty() and not b.is_empty():
					_swap_places(a[0], b[0])
			"swap_wiz":
				for t in _duelyst_targets(i, c, str(e.get("who", "")), e, k):
					_swap_places(t, s["players"][i])
			"wiz_jump":
				var w: Dictionary = s["players"][i]
				w["x"] += FMath.cos_a(w["face"]) * n * ONE / TRIG
				w["y"] += FMath.sin_a(w["face"]) * n * ONE / TRIG
				w["x"] = clampi(w["x"], Data.WIZ_R * ONE, (Data.ARENA_W - Data.WIZ_R) * ONE)
				w["y"] = clampi(w["y"], Data.WIZ_R * ONE, (Data.ARENA_H - Data.WIZ_R) * ONE)
				_fx(w["x"], w["y"], FX_SUMMON, -1)
			"flicker":
				var foes: Array = _duelyst_targets(i, c, "near_enemy", {}, k)
				if not foes.is_empty():
					var w: Dictionary = s["players"][i]
					_fx(w["x"], w["y"], FX_VANISH, -1)
					w["x"] = clampi(foes[0]["x"] + (50 if i == 0 else -50) * ONE, Data.WIZ_R * ONE, (Data.ARENA_W - Data.WIZ_R) * ONE)
					w["y"] = foes[0]["y"]
					w["face"] = 128 if i == 0 else 0  # Facing its back.
					_fx(w["x"], w["y"], FX_SUMMON, -1)
			"grant_bs":
				for t in _duelyst_targets(i, c, str(e.get("who", "")), e, k):
					t["pbs"] = t.get("pbs", 0) + n
					_to_back_line(i, t)  # Obscuring Blow: it's a backstabber now.
			"mantra":
				var times: int = s["players"][i].get("spell_frames", []).size()
				if times > 0:
					_duelyst_run(i, c, [{"do": "drain", "n": 2 * times}])
			"shove":
				for t in _duelyst_targets(i, c, str(e.get("who", "")), e, k):
					t["x"] += (n if i == 0 else -n) * ONE  # Back toward its own side.
					_clamp_pos(t, _radius(t) / ONE)
					t["hx"] = t["x"]
					t["hy"] = t["y"]
					t["tgt"] = -1
			"ambush":
				var ids: Array = e.get("ids", [])
				for m in maxi(1, n):
					if ids.is_empty():
						break
					var w: Dictionary = s["players"][i]
					_spawn_creature(ids[FMath.hash2(s["frame"] + m, 3911 + k) % ids.size()], i, w["x"], w["y"], 0 if i == 0 else 128, w["y"])
					var nc: Dictionary = s["cr"].back()
					_to_back_line(i, nc)
					nc["y"] = clampi(nc["y"] + (m - 1) * 70 * ONE, _radius(nc), Data.ARENA_H * ONE - _radius(nc))
					nc["py"] = nc["y"]
					nc["hy"] = nc["y"]
			"copy_stunned":
				var st: Array = s["cr"].filter(func(o): return _alive(o) and o["frozen"] > 0 and not o.has("egg_of"))
				if not st.is_empty():
					var best: Dictionary = st[0]
					for o in st:
						if FMath.dist2(c["x"], c["y"], o["x"], o["y"]) < FMath.dist2(c["x"], c["y"], best["x"], best["y"]):
							best = o
					var at := _duelyst_spot(i, c, "near_wiz", k)
					_spawn_creature(best["card"], i, at[0], at[1], 0 if i == 0 else 128, at[1])
			"next":
				# A "the next one you cast" boost: one more stack, and 5 s from now.
				var key := str(e["key"])
				var pl: Dictionary = s["players"][i]
				pl[key + "_n"] = next_stacks(pl, key) + 1
				pl[key + "_until"] = s["frame"] + Data.NEXT_CAST
			"bb_set":
				if int(e.get("card", -1)) >= 0:
					s["players"][i]["bb_set"] = int(e["card"])  # Geomancer: for the rest of the duel.
			"copy_spell":
				# Mind-Cage Oni: the sorcery the enemy just cast goes off for us too.
				if _cur_spell >= 0 and Data.CARDS[_cur_spell]["fx"] == Data.FX_DUELYST_SPELL and _free_casts < 4:
					var spell := _cur_spell
					_free_casts += 1
					_duelyst_spell(i, s["players"][i], spell)
					_free_casts -= 1
					_cur_spell = spell
			"copy_summoned":
				if not _summoned.is_empty():
					var at := _duelyst_spot(i, c, "near_wiz", k)
					_spawn_creature(int(_summoned.get("sent_of", _summoned["card"])), i, at[0], at[1], 0 if i == 0 else 128, at[1])
			"swap_summoned":
				if not _summoned.is_empty() and _alive(_summoned) and c.has("card"):
					_swap_places(c, _summoned)
			"devour":
				var r2 := Data.NEAR_RANGE * ONE
				for o in s["cr"].duplicate():
					if o != c and o["own"] == i and _alive(o) and FMath.dist2(c["x"], c["y"], o["x"], o["y"]) <= r2 * r2:
						_kill_creature(o, -1, false)
						c["pp"] = c.get("pp", 0) + 2  # Deepfire Devourer: +2/+2 for each.
						c["pt"] = c.get("pt", 0) + 2
			"swap_self":
				var foes: Array = _duelyst_targets(i, c, "near_enemy", {"not_egg": true}, k)
				if not foes.is_empty() and c.has("card"):
					_swap_places(c, foes[0])
			"enable":
				if e.get("if_egg", false) and not s["cr"].any(func(o): return o["own"] == i and _alive(o) and o.has("egg_of")):
					continue  # Embryotic Insight: only with an Egg of ours.
				for m in maxi(1, n):
					_enable(i)
				for m in int(e.get("foe", 0)):
					_enable(1 - i)  # "Both players draw": the enemy enables too.
			"enable_per":
				for m in _duelyst_targets(i, c, str(e.get("who", "")), e, k).size():
					_enable(i)
			"gfight":
				for t in _duelyst_targets(i, c, str(e.get("who", "")), e, k):
					t["gfight"] = e.get("effects", [])  # Lionheart Blessing.
			"mana_gain":
				# Seeking Eye: mana for us (n) and for the enemy ("foe"), into each one's first line.
				for pi in 2:
					var gain: int = n if pi == i else int(e.get("foe", 0))
					var pl: Dictionary = s["players"][pi]
					if gain > 0 and not pl["lines"].is_empty():
						_add_mana(pl, pl["lines"][0], gain)
						_fx(pl["x"], pl["y"], FX_MANA, pl["lines"][0])
			"pull":
				for t in _duelyst_targets(i, c, str(e.get("who", "")), e, k):
					var w: Dictionary = s["players"][i]
					_fx(t["x"], t["y"], FX_VANISH, Data.CARDS[t["card"]]["c"])
					t["x"] = w["x"] + (50 if i == 0 else -50) * ONE
					t["y"] = w["y"]
					_clamp_pos(t, _radius(t) / ONE)
					t["hx"] = t["x"]
					t["hy"] = t["y"]
					t["tgt"] = -1
			"heal_per_friend":
				var mine: int = s["cr"].filter(func(o): return o["own"] == i and _alive(o)).size()
				_duelyst_run(i, c, [{"do": "heal", "who": "own_wiz", "n": n * mine}])
			"martyr":
				for t in _duelyst_targets(i, c, str(e.get("who", "")), e, k):
					var left: int = maxi(_toughness(t) - t["dmg"], 0)
					var ow: Dictionary = s["players"][t["own"]]
					_kill_creature(t, -1, false)
					if ow["st"] != ST_DEAD:
						_gain_life(ow, left)  # Martyrdom.
						_healed()
			"double_health":
				for t in _duelyst_targets(i, c, str(e.get("who", "")), e, k):
					t["pt"] = t.get("pt", 0) + _toughness(t)
			"double_stats":
				for t in _duelyst_targets(i, c, str(e.get("who", "")), e, k):
					t["pp"] = t.get("pp", 0) + _power(t)
					t["pt"] = t.get("pt", 0) + _toughness(t)
			"wiz_flag":
				s["players"][i][str(e["key"])] = true
			"foe_timer":
				s["players"][1 - i][str(e["key"]) + "_until"] = s["frame"] + Data.WIZ_TURN
			"bamboozle":
				for t in _duelyst_targets(i, c, str(e.get("who", "")), e, k):
					if Data.CARDS[t["card"]]["n"] == "Panddo":
						_kill_creature(t, -1, false)
					else:
						var pd := Data.card_id_any("Panddo")
						if pd >= 0:
							_transform(t, pd)
			"defile":
				# Artifact Defiler / Rasha's Curse: the enemy's artifacts break (n: just that many).
				var o: Dictionary = s["players"][1 - i]
				var gone := 0
				for a in o["ench"].duplicate():
					if Data.CARDS[a[0]]["fx"] == Data.FX_ARTIFACT and (n <= 0 or gone < n):
						o["ench"].erase(a)
						o["graveyard"].append(a[0])
						gone += 1
				if gone > 0:
					_fx(o["x"], o["y"], FX_BURN, -1)
			"repair":
				for a in s["players"][i]["ench"]:
					if Data.CARDS[a[0]]["fx"] == Data.FX_ARTIFACT:
						a[2] = Data.DUELYST_ARTIFACT_DUR
			"mirror":
				# Mirage Master: it becomes a copy of the closest enemy creature.
				var foes: Array = _duelyst_targets(i, c, "near_enemy", {"not_egg": true}, k)
				if not foes.is_empty() and c.has("card"):
					_transform(c, foes[0]["card"])
			"summon_random":
				var ids: Array = e.get("ids", [])
				if not ids.is_empty():
					var at := _duelyst_spot(i, c, str(e.get("where", "near")), k * 7)
					_spawn_creature(ids[FMath.hash2(s["frame"], 4421 + k) % ids.size()], i, at[0], at[1], 0 if i == 0 else 128, at[1])
					if int(e.get("bonus", 0)) > 0:
						s["cr"].back()["pp"] = int(e["bonus"])  # Vespyric Call: +1/+1.
						s["cr"].back()["pt"] = int(e["bonus"])
			"equip":
				if int(e.get("card", -1)) >= 0:
					_equip(s["players"][i], int(e["card"]))
			"equip_random":
				var ids: Array = e.get("ids", [])
				for m in maxi(1, n):
					if not ids.is_empty():
						_equip(s["players"][i], ids[FMath.hash2(s["frame"] + m, 6007 + k) % ids.size()])
			"droplift":
				var o: Dictionary = s["players"][1 - i]
				var arts: Array = o["ench"].filter(func(a): return Data.CARDS[a[0]]["fx"] == Data.FX_ARTIFACT)
				if not arts.is_empty():
					var a: Array = arts[FMath.hash2(s["frame"], 3331) % arts.size()]
					o["ench"].erase(a)
					_equip(s["players"][i], a[0])
			"threaten":
				for t in _duelyst_targets(i, c, str(e.get("who", "")), e, k):
					_threaten(t, i)  # Psychic Conduit: until it respawns.
			"zero_pow":
				for t in _duelyst_targets(i, c, str(e.get("who", "")), e, k):
					t["tpow"] = t.get("tpow", 0) - _power(t)
			"equalize":
				for t in _duelyst_targets(i, c, str(e.get("who", "")), e, k):
					t["pt"] = t.get("pt", 0) + _power(t) - _toughness(t)
					if t["dmg"] >= _toughness(t):
						_kill_creature(t, -1)
			"obelysk_dervish":
				for o in s["cr"].duplicate():
					if o["own"] == i and _alive(o) and str(Data.CARDS[o["card"]]["n"]).contains("Obelysk"):
						var dv := Data.card_id_any("Wind Dervish")
						if dv >= 0:
							var at := _duelyst_spot(i, o, "near", k)
							_spawn_creature(dv, i, at[0], at[1], 0 if i == 0 else 128, at[1])
			"star_fury":
				# A creature of ours in front of each enemy (creature and general).
				var tok: int = int(e.get("card", -1))
				if tok >= 0:
					var marks: Array = s["cr"].filter(func(o): return o["own"] != i and _alive(o))
					if s["players"][1 - i]["st"] != ST_DEAD:
						marks.append(s["players"][1 - i])
					for o in marks:
						_spawn_creature(tok, i, o["x"], o["y"], 0 if i == 0 else 128, o["y"])
						var nc: Dictionary = s["cr"].back()
						nc["x"] = o["x"] + (-40 if i == 0 else 40) * ONE
						nc["y"] = o["y"]
						_clamp_pos(nc, _radius(nc) / ONE)
						nc["hx"] = nc["x"]
						nc["hy"] = nc["y"]
			"transform_stolen":
				# Blood of Air: what we just took becomes a Wind Dervish that stays.
				var last: Dictionary = s.get("_last_steal", {})
				for t in s["cr"]:
					if t["id"] == int(s.get("last_steal", -1)) and _alive(t):
						_transform(t, int(e.get("card", -1)))
						t["keep"] = true
			"cadence":
				for t in _duelyst_targets(i, c, str(e.get("who", "")), e, k):
					var pw := _power(t)
					_kill_creature(t, -1, false)
					if pw > 0 and s["players"][1 - i]["st"] != ST_DEAD:
						hurt_wizard(1 - i, pw, s["players"][i]["x"], s["players"][i]["y"], false, true)
			"necrotic":
				# Necrotic Sphere: every creature near us dies; a Wraithling of ours for each.
				var w: Dictionary = s["players"][i]
				var rr := Data.NEAR_RANGE * ONE
				var wr := Data.card_id_any("Wraithling")
				for t in s["cr"].duplicate():
					if _alive(t) and FMath.dist2(w["x"], w["y"], t["x"], t["y"]) <= rr * rr:
						var at := [t["x"], t["y"]]
						_kill_creature(t, -1, false)
						if wr >= 0:
							_spawn_creature(wr, i, at[0], at[1], 0 if i == 0 else 128, at[1])
			"gwatch":
				for t in _duelyst_targets(i, c, str(e.get("who", "")), e, k):
					t["gwatch"] = e.get("effects", [])
			"lure":
				for t in _duelyst_targets(i, c, str(e.get("who", "")), e, k):
					var at := _duelyst_spot(i, t, "random", 41)
					t["x"] = at[0]
					t["y"] = at[1]
					t["hx"] = at[0]
					t["hy"] = at[1]
					t["tgt"] = -1
			"egg_plus":
				for t in _duelyst_targets(i, c, str(e.get("who", "")), e, k):
					if not t.has("egg_of"):
						_make_egg(t)
						t["egg_bonus"] = n  # Consuming Rebirth: it hatches with +N/+N.
			"unbirth":
				var tp := 0
				var tt := 0
				for t in s["cr"].duplicate():
					if t["own"] == i and _alive(t):
						tp += _power(t)
						tt += _toughness(t)
						_kill_creature(t, -1, false)
				if int(e.get("card", -1)) >= 0:
					var w: Dictionary = s["players"][i]
					_spawn_creature(int(e["card"]), i, w["x"] + (60 if i == 0 else -60) * ONE, w["y"], 0 if i == 0 else 128, w["y"])
					var ab: Dictionary = s["cr"].back()
					ab["pp"] = tp
					ab["pt"] = tt
			"doom":
				var o: Dictionary = s["players"][1 - i]
				if int(o.get("doom_at", 0)) <= 0:
					o["doom_at"] = s["frame"] + 3 * Data.WIZ_TURN
			"betrayal":
				var o: Dictionary = s["players"][1 - i]
				var rr := Data.NEAR_RANGE * ONE
				for t in s["cr"].duplicate():
					if t["own"] == 1 - i and _alive(t) and o["st"] != ST_DEAD and FMath.dist2(o["x"], o["y"], t["x"], t["y"]) <= rr * rr:
						hurt_wizard(1 - i, _power(t), t["x"], t["y"], false, true)
			"deathmark":
				for t in _duelyst_targets(i, c, str(e.get("who", "")), e, k):
					t["deathmark"] = true
			"drain_per_tribe":
				var cnt: int = s["cr"].filter(func(o): return o != c and o["own"] == i and _alive(o) and Data.has_type(o["card"], str(e["tribe"]))).size()
				if cnt > 0:
					_duelyst_run(i, c, [{"do": "drain", "n": cnt}])
			"raise_tribe":
				var g: Array = s["players"][i]["graveyard"]
				var m := 0
				for id in g.duplicate():
					if Data.CARDS[id]["k"] == Data.CREATURE and Data.has_type(id, str(e["tribe"])) and not Data.CARDS[id].get("token", false):
						var at := _duelyst_spot(i, c, "near", m)
						m += 1
						g.erase(id)
						_spawn_creature(id, i, at[0], at[1], 0 if i == 0 else 128, at[1])
			"raise_random":
				var g: Array = s["players"][i]["graveyard"].filter(func(id): return Data.CARDS[id]["k"] == Data.CREATURE and not Data.CARDS[id].get("token", false))
				if not g.is_empty():
					var id: int = g[FMath.hash2(s["frame"], 9001) % g.size()]
					s["players"][i]["graveyard"].erase(id)
					var at := _duelyst_spot(i, c, "near_wiz", k)
					_spawn_creature(id, i, at[0], at[1], 0 if i == 0 else 128, at[1])
			"copy_victim":
				# Thunderclap: a copy (ours) of the creature our punch just destroyed.
				var vid: int = int(s.get("last_victim", -1))
				if vid >= 0:
					var at := _duelyst_spot(i, c, "here", k)
					_spawn_creature(vid, i, at[0], at[1], 0 if i == 0 else 128, at[1])
			"shield_wiz":
				s["players"][i]["shield"] = maxi(int(s["players"][i]["shield"]), Data.WIZ_TURN)  # Concealing Shroud.
			"invuln":
				for t in _duelyst_targets(i, c, str(e.get("who", "")), e, k):
					t["tinv"] = true
			"set_stats":
				for t in _duelyst_targets(i, c, str(e.get("who", "")), e, k):
					t["p"] = int(e["p"])
					t["t"] = int(e["t"])
					t["pp"] = 0
					t["pt"] = 0
					t["dmg"] = 0
					_fx(t["x"], t["y"], FX_WAVE, Data.CARDS[t["card"]]["c"])
			"transform":
				for t in _duelyst_targets(i, c, str(e.get("who", "")), e, k):
					_transform(t, int(e.get("card", -1)))
					if e.has("then") and _alive(t):
						_duelyst_run(i, t, e["then"])
			"bounce":
				for t in _duelyst_targets(i, c, str(e.get("who", "")), e, k):
					_vanish(t)
			"blitz":
				# Lightning Blitz: to random spots on the enemy's half.
				var mn := 0
				for t in _duelyst_targets(i, c, str(e.get("who", "")), e, k):
					var at := _duelyst_spot(1 - i, t, "random", k * 11 + mn)
					mn += 1
					_fx(t["x"], t["y"], FX_VANISH, Data.CARDS[t["card"]]["c"])
					t["x"] = at[0]
					t["y"] = at[1]
					t["hx"] = at[0]
					t["hy"] = at[1]
					t["tgt"] = -1
					_fx(t["x"], t["y"], FX_SUMMON, Data.CARDS[t["card"]]["c"])
			"deathgrip":
				for t in _duelyst_targets(i, c, str(e.get("who", "")), e, k):
					hurt_creature(t, n, -1, i)
					if not _alive(t):
						_gain_crystal(s["players"][i])  # Mana Deathgrip.
						_fx(s["players"][i]["x"], s["players"][i]["y"], FX_ORB, -1)
			"gdw":
				for t in _duelyst_targets(i, c, str(e.get("who", "")), e, k):
					t["gdw"] = e.get("effects", [])
			"double_buffs":
				for t in _duelyst_targets(i, c, str(e.get("who", "")), e, k):
					t["pp"] = t.get("pp", 0) * 2 if t.get("pp", 0) > 0 else t.get("pp", 0)
					t["pt"] = t.get("pt", 0) * 2 if t.get("pt", 0) > 0 else t.get("pt", 0)
			"wall_free":
				for t in _duelyst_targets(i, c, str(e.get("who", "")), e, k):
					t["wall_free"] = true
			"dispel":
				for t in _duelyst_targets(i, c, str(e.get("who", "")), e, k):
					for key in ["pp", "pt", "tpow", "tbuff", "ttough", "pkw", "tkw"]:
						t[key] = 0
					t["pfly"] = false
					t["tfly"] = false
					t["dshield"] = false
					_fx(t["x"], t["y"], FX_WAVE, Data.BLUE)
					if t["dmg"] >= _toughness(t):
						_kill_creature(t, -1)
			"reflect":
				# Flawless Reflection: everything near our closest creature becomes a copy of it.
				var src: Array = _duelyst_targets(i, c, "near_friend", {"not_egg": true}, k)
				if not src.is_empty():
					var x0: Dictionary = src[0]
					var rr := Data.NEAR_RANGE * ONE
					for t in s["cr"].duplicate():
						if t != x0 and _alive(t) and FMath.dist2(x0["x"], x0["y"], t["x"], t["y"]) <= rr * rr:
							_transform(t, x0["card"])
			"egg_morph":
				# Egg Morph: the closest enemy creature turns into an Egg, else our closest Egg hatches.
				var foes: Array = _duelyst_targets(i, c, "near_enemy", {"not_egg": true}, k)
				if not foes.is_empty():
					_make_egg(foes[0])
				else:
					_duelyst_run(i, c, [{"do": "hatch"}])
			"pupabomb":
				var mine: Array = _duelyst_targets(i, c, "own_egg", e, k)
				if not mine.is_empty():
					var egg: Dictionary = mine[0]
					var r2 := Data.NEAR_RANGE * ONE
					for t in s["cr"].duplicate():
						if t["own"] != i and _alive(t) and FMath.dist2(egg["x"], egg["y"], t["x"], t["y"]) <= r2 * r2:
							hurt_creature(t, n, -1, i)
					var foe: Dictionary = s["players"][1 - i]
					if foe["st"] != ST_DEAD and FMath.dist2(egg["x"], egg["y"], foe["x"], foe["y"]) <= r2 * r2:
						hurt_wizard(1 - i, n, egg["x"], egg["y"], false, true)
					_fx(egg["x"], egg["y"], FX_BOOM, Data.MAGMAR)
					_kill_creature(egg, -1, false)
			"copy_friend":
				for t in _duelyst_targets(i, c, "near_friend", {"not_egg": true, "max_cost": e.get("max_cost", 99)}, k):
					for m in maxi(1, n):
						var at := _duelyst_spot(i, t, "near", k * 7 + m)
						_spawn_creature(t["card"], i, at[0], at[1], 0 if i == 0 else 128, at[1])
			"egg_random":
				var pool: Array = e.get("pool", [])
				for m in maxi(1, n):
					if pool.is_empty():
						break
					var at := _duelyst_spot(i, c, "random", k * 7 + m)
					_spawn_egg(pool[FMath.hash2(s["frame"] + m, 7717 + k) % pool.size()], i, at[0], at[1])
			"egg_general":
				var spr := str(Data.precon(s["players"][i]["wiz"]).get("sprite", ""))
				var copy: int = int(Data.GENERAL_COPIES.get(spr, -1))
				if copy < 0 and not Data.GENERAL_COPIES.is_empty():
					copy = int(Data.GENERAL_COPIES.values()[0])
				if copy >= 0:
					var at := _duelyst_spot(i, c, str(e.get("where", "near_wiz")), k * 7)
					_spawn_egg(copy, i, at[0], at[1])
					s["cr"].back()["gen_copy"] = true  # It hatches with our general's damage and health then.
			"stun_wiz":
				var w2: Dictionary = s["players"][1 - i]
				if w2["st"] != ST_DEAD:
					w2["frozen"] = maxi(w2["frozen"], Data.FREEZE_CREATURES / 2)
					_fx(w2["x"], w2["y"], FX_FREEZE, -1)
			"mana_loss":
				for pl in s["players"]:
					for m in n:
						var best := -1
						for li in pl["mana"].size():
							if pl["mana"][li] > 0 and (best < 0 or pl["mana"][li] > pl["mana"][best]):
								best = li
						if best >= 0:
							pl["mana"][best] -= 1
			"morph":
				# Metamorphosis: a 1/1 until it respawns (damage gone).
				for t in _duelyst_targets(i, c, str(e.get("who", "")), e, k):
					if t.has("card"):
						t["dmg"] = 0
						t["tpow"] = t.get("tpow", 0) + int(e.get("p", 1)) - _power(t)
						t["ttough"] = t.get("ttough", 0) + int(e.get("t", 1)) - _toughness(t)
						_fx(t["x"], t["y"], FX_WAVE, Data.MAGMAR)
			"self_hit":
				# Homeostatic Rebuke: each hits itself for its attack (all worked out first).
				var hits := []
				for t in _duelyst_targets(i, c, str(e.get("who", "")), e, k):
					if t.has("card"):
						hits.append([t, _power(t)])
				for h in hits:
					if _alive(h[0]) and h[1] > 0:
						hurt_creature(h[0], h[1], -1, i)
			"thump":
				for t in _duelyst_targets(i, c, str(e.get("who", "")), e, k):
					t["tpow"] = t.get("tpow", 0) + n
					t["kin_to"] = int(e.get("card", -1))  # A Kin when it next respawns.
					_fx(t["x"], t["y"], FX_HEAL, Data.CARDS[t["card"]]["c"])
			"mend":
				for t in _duelyst_targets(i, c, str(e.get("who", "")), e, k):
					if t.has("card"):
						t["dmg"] = maxi(t["dmg"] - n, 0)
						_fx(t["x"], t["y"], FX_HEAL, Data.CARDS[t["card"]]["c"])
						_healed()
						if e.has("then") and _alive(t):
							_duelyst_run(i, t, e["then"])  # Holy Immolation.
			"tbuff":
				for t in _duelyst_targets(i, c, str(e.get("who", "")), e, k):
					t["tbuff"] = t.get("tbuff", 0) + n  # +N/+N until it respawns.
					_fx(t["x"], t["y"], FX_HEAL, Data.CARDS[t["card"]]["c"])
			"punch_once":
				# Overload: the next punch that lands deals +n (it doesn't stack).
				s["players"][i]["next_punch"] = maxi(int(s["players"][i].get("next_punch", 0)), n)
				_fx(s["players"][i]["x"], s["players"][i]["y"], FX_HEAL, -1)
			"punch":
				s["players"][i]["punch_bonus"] = int(s["players"][i].get("punch_bonus", 0)) + n
				_fx(s["players"][i]["x"], s["players"][i]["y"], FX_HEAL, -1)
			"wiz_timer":
				s["players"][i][str(e["key"]) + "_until"] = s["frame"] + Data.WIZ_TURN * int(e.get("turns", 1))
			"blink":
				for t in _duelyst_targets(i, c, str(e.get("who", "")), e, k):
					var w: Dictionary = s["players"][i]
					_fx(t["x"], t["y"], FX_VANISH, Data.CARDS[t["card"]]["c"])
					t["x"] = clamp_to_side(i, w["x"] + (40 if i == 0 else -40) * ONE, _radius(t))
					t["y"] = w["y"]
					t["hx"] = t["x"]
					t["hy"] = t["y"]
					t["tgt"] = -1
					_fx(t["x"], t["y"], FX_SUMMON, Data.CARDS[t["card"]]["c"])
			"swap":
				for t in _duelyst_targets(i, c, str(e.get("who", "")), e, k):
					var tp: int = t["p"]
					t["p"] = t["t"]
					t["t"] = tp
					t["dmg"] = 0
					_fx(t["x"], t["y"], FX_HEAL, Data.CARDS[t["card"]]["c"])
			"egg":
				var of: int = c["card"] if str(e.get("of", "")) == "self" and c.has("card") else int(e.get("card", -1))
				if of >= 0:
					var at := _duelyst_spot(i, c, str(e.get("where", "near")), k * 7)
					_spawn_egg(of, i, at[0], at[1])
			"hatch":
				var eggs: Array = s["cr"].filter(func(o): return o["own"] == i and _alive(o) and o.has("egg_of"))
				if not eggs.is_empty():
					var best: Dictionary = eggs[0]
					for o in eggs:
						if FMath.dist2(c["x"], c["y"], o["x"], o["y"]) < FMath.dist2(c["x"], c["y"], best["x"], best["y"]):
							best = o
					_hatch(best)
			"hatch_all":
				for o in s["cr"].duplicate():
					if o["own"] == i and _alive(o) and o.has("egg_of"):
						_hatch(o)  # Morin-Khur.
			"egg_all":
				for o in s["cr"].duplicate():
					if o["own"] == i and o != c and _alive(o) and not o.has("egg_of"):
						_spawn_egg(o["card"], i, o["x"] + (-36 if i == 0 else 36) * ONE, o["y"])  # Behind it.
			"egg_self":
				if c.has("card") and c["st"] != CR_DEAD and not c.has("egg_of"):
					_make_egg(c)  # Erratic Raptyr: right after its fight (it's just vanishing).
			"fullheal":
				for t in _duelyst_targets(i, c, str(e.get("who", "")), e, k):
					if t.has("card"):
						t["dmg"] = 0
						_fx(t["x"], t["y"], FX_HEAL, Data.CARDS[t["card"]]["c"])
			"grant":
				# Provoke / Flying / Forcefield, for good (or until it respawns: "this turn").
				var kw_name := str(e.get("kw", ""))
				var tmp: bool = e.get("until_respawn", false)
				for t in _duelyst_targets(i, c, str(e.get("who", "")), e, k):
					if not t.has("card"):
						continue
					match kw_name:
						"Flying":
							t["tfly" if tmp else "pfly"] = true
						"Provoke":
							t["tkw" if tmp else "pkw"] = t.get("tkw" if tmp else "pkw", 0) | Data.KW_PROVOKE
						"Celerity":
							t["tkw" if tmp else "pkw"] = t.get("tkw" if tmp else "pkw", 0) | Data.KW_DOUBLE_STRIKE
						"Deathtouch":
							t["tkw" if tmp else "pkw"] = t.get("tkw" if tmp else "pkw", 0) | Data.KW_DEATHTOUCH
						"Hexproof":
							t["tkw" if tmp else "pkw"] = t.get("tkw" if tmp else "pkw", 0) | Data.KW_HEXPROOF
						"Frenzy":
							t["pfrenzy"] = true
						"Forcefield":
							t["tkw" if tmp else "pkw"] = t.get("tkw" if tmp else "pkw", 0) | Data.KW_DIVINE_SHIELD
							t["dshield"] = true
					_fx(t["x"], t["y"], FX_HEAL, Data.CARDS[t["card"]]["c"])
			"crystal":
				_gain_crystal(s["players"][i])
				_fx(c["x"], c["y"], FX_ORB, -1)
			"fight":
				for t in _duelyst_targets(i, c, "near_enemy", e, k):
					var mine := _power(c)
					var theirs := _power(t)
					hurt_creature(t, mine, c["id"])
					if _alive(c):
						hurt_creature(c, theirs, t["id"])
			"copy", "resummon":
				var times: int = maxi(1, n) if str(e["do"]) == "copy" else 1
				for m in times:
					var at := _duelyst_spot(i, c, str(e.get("where", "near")), k * 7 + m)
					_spawn_creature(c["card"], i, at[0], at[1], 0 if i == 0 else 128, at[1])
			"summon":
				var tok: int = int(e.get("card", -1))
				if tok < 0:
					continue
				for m in maxi(1, n):
					var at := _duelyst_spot(i, c, str(e.get("where", "near")), k * 7 + m)
					_spawn_creature(tok, i, at[0], at[1], 0 if i == 0 else 128, at[1])
					if str(e.get("where", "")) == "around_foe":
						var nc: Dictionary = s["cr"].back()  # Clamped to our side when made: put it there.
						nc["x"] = at[0]
						nc["y"] = at[1]
						nc["hx"] = at[0]
						nc["hy"] = at[1]
						nc["px"] = at[0]
						nc["py"] = at[1]
					if e.get("trait", false):
						_random_trait(s["cr"].back(), m)  # Pandora's Spirit Wolf.


## The things a Duelyst effect hits (see _duelyst_effects): creatures (dicts with "card") and
## wizards (player dicts). `e` can ask for "max_p" (attack N or less) or "random".
func _duelyst_targets(i: int, c: Dictionary, who: String, e: Dictionary, salt: int) -> Array:
	var r := Data.NEAR_RANGE * ONE
	var near := func(o: Dictionary) -> bool: return FMath.dist2(c["x"], c["y"], o["x"], o["y"]) <= r * r
	var me: Dictionary = s["players"][i]
	var foe: Dictionary = s["players"][1 - i]
	var pool := []
	match who:
		"own_wiz":
			return [me]
		"enemy_wiz":
			return [foe] if foe["st"] != ST_DEAD else []
		"both_wiz":
			return [me, foe]
		"all_friends":
			var only := str(e.get("name_is", ""))
			var tribe := str(e.get("tribe", ""))
			var walls: bool = e.get("walls", false)
			return s["cr"].filter(func(o): return o["own"] == i and o != c and _alive(o) \
				and (only == "" or Data.CARDS[o["card"]]["n"] == only) \
				and (tribe == "" or Data.has_type(o["card"], tribe)) and (not walls or Data.CARDS[o["card"]].get("wall", false)))
		"self":
			return [c] if c.has("card") and _alive(c) else []
		"fight_foe":
			var ff := find_creature(c.get("foe", -1)) if c.has("card") else {}
			return [ff] if not ff.is_empty() and _alive(ff) else []
		"centre_all":
			# "The center column": everything near the middle line.
			var mid := Data.ARENA_W / 2 * ONE
			pool = s["cr"].filter(func(o): return _alive(o) and absi(o["x"] - mid) <= r / 2)
			for w in [me, foe]:
				if w["st"] != ST_DEAD and absi(w["x"] - mid) <= r / 2:
					pool.append(w)
			return pool
		"own_half_all":
			# Everything on player i's half, its own general too (Avalanche).
			var half := Data.ARENA_W / 2 * ONE
			var mine := func(x: int) -> bool: return (x < half) if i == 0 else (x >= half)
			pool = s["cr"].filter(func(o): return _alive(o) and mine.call(o["x"]))
			for w in [me, foe]:
				if w["st"] != ST_DEAD and mine.call(w["x"]):
					pool.append(w)
			return pool
		"summoned":
			return [_summoned] if not _summoned.is_empty() and _alive(_summoned) else []
		"row_friends":
			return s["cr"].filter(func(o): return o["own"] == i and _alive(o) and absi(o["y"] - c["y"]) <= r / 2)
		"lonely_enemies":
			# Enemies with no other enemy near them (Lost in the Desert).
			var all_e: Array = s["cr"].filter(func(o): return o["own"] != i and _alive(o))
			if foe["st"] != ST_DEAD:
				all_e.append(foe)
			return all_e.filter(func(o): return not all_e.any(func(q): return q != o and FMath.dist2(o["x"], o["y"], q["x"], q["y"]) <= r * r))
		"own_egg":
			pool = s["cr"].filter(func(o): return o["own"] == i and _alive(o) and o.has("egg_of"))
		"lowest_any":
			pool = s["cr"].filter(func(o): return o != c and _alive(o))
			if not pool.is_empty():
				var low: int = pool.map(func(o): return _power(o)).min()
				pool = pool.filter(func(o): return _power(o) == low)
		"enemy_area", "area_all", "area_friends", "enemy_area_wiz":
			# Around the enemy creature closest to c (worked out once per effect list).
			if _area.is_empty():
				var near_foes: Array = s["cr"].filter(func(o): return o["own"] != i and _alive(o))
				if near_foes.is_empty():
					return []
				var best: Dictionary = near_foes[0]
				for o in near_foes:
					if FMath.dist2(c["x"], c["y"], o["x"], o["y"]) < FMath.dist2(c["x"], c["y"], best["x"], best["y"]):
						best = o
				_area = [best["x"], best["y"]]
			var ax: int = _area[0]
			var ay: int = _area[1]
			var area: Array = s["cr"].filter(func(o): return _alive(o) and FMath.dist2(ax, ay, o["x"], o["y"]) <= r * r \
				and (who == "area_all" or (o["own"] != i) == (who in ["enemy_area", "enemy_area_wiz"])))
			if who == "enemy_area_wiz" and foe["st"] != ST_DEAD and FMath.dist2(ax, ay, foe["x"], foe["y"]) <= r * r:
				area.append(foe)
			return area
		"random_any":
			pool = s["cr"].filter(func(o): return o != c and _alive(o))
			for w in [me, foe]:
				if w["st"] != ST_DEAD:
					pool.append(w)
		"row_enemies":
			# "This row": enemy creatures level with it (within half the nearby range up or down).
			return s["cr"].filter(func(o): return o["own"] != i and _alive(o) and absi(o["y"] - c["y"]) <= r / 2)
		"all_enemies":
			return s["cr"].filter(func(o): return o["own"] != i and _alive(o))
		"all_enemies_wiz":
			pool = s["cr"].filter(func(o): return o["own"] != i and _alive(o))
			if foe["st"] != ST_DEAD:
				pool.append(foe)
			return pool
		"all_minions":
			pool = s["cr"].filter(func(o): return o != c and _alive(o))
			if e.has("max_p"):
				pool = pool.filter(func(o): return _power(o) <= int(e["max_p"]))
			if e.has("max_cost"):
				pool = pool.filter(func(o): return int(Data.CARDS[o["card"]]["cost"]) <= int(e["max_cost"]) and not o.has("egg_of"))
			if e.get("far", false):
				pool = pool.filter(func(o): return _far_from_generals(o))
			return pool
		"all":
			pool = s["cr"].filter(func(o): return o != c and _alive(o))
			for w in [me, foe]:
				if w["st"] != ST_DEAD:
					pool.append(w)
			return pool
		"around_enemy_wiz":
			return s["cr"].filter(func(o): return o["own"] != i and _alive(o) \
				and FMath.dist2(foe["x"], foe["y"], o["x"], o["y"]) <= r * r)
		"near_all":
			pool = s["cr"].filter(func(o): return o != c and _alive(o) and near.call(o))
			for w in [me, foe]:
				if w["st"] != ST_DEAD and near.call(w):
					pool.append(w)
			return pool
		"near_enemies":
			return s["cr"].filter(func(o): return o["own"] != i and _alive(o) and near.call(o))
		"near_enemies_wiz":
			pool = s["cr"].filter(func(o): return o["own"] != i and _alive(o) and near.call(o))
			if foe["st"] != ST_DEAD and near.call(foe):
				pool.append(foe)
			return pool
		"near_friends":
			return s["cr"].filter(func(o): return o["own"] == i and o != c and _alive(o) and near.call(o))
		"ranged_enemy":
			pool = s["cr"].filter(func(o): return o["own"] != i and _alive(o) and Data.CARDS[o["card"]]["fx"] == Data.FX_RANGED)
		"enemy":
			pool = s["cr"].filter(func(o): return o["own"] != i and _alive(o))
			if foe["st"] != ST_DEAD:
				pool.append(foe)
		# One "nearby" creature: on Duelyst's grid that's the next square; on this court, where a
		# creature appears by its wizard, it's the closest one anywhere.
		"near_enemy":
			pool = s["cr"].filter(func(o): return o["own"] != i and _alive(o))
		"near_friend":
			pool = s["cr"].filter(func(o): return o["own"] == i and o != c and _alive(o))
		"near_any":
			pool = s["cr"].filter(func(o): return o != c and _alive(o))
	if e.has("max_p"):
		pool = pool.filter(func(o): return o.has("card") and _power(o) <= int(e["max_p"]))
	if e.get("damaged", false):
		pool = pool.filter(func(o): return o.has("card") and o["dmg"] > 0)
	if e.get("not_egg", false):
		pool = pool.filter(func(o): return not o.has("egg_of"))
	if str(e.get("tribe", "")) != "":
		pool = pool.filter(func(o): return o.has("card") and Data.has_type(o["card"], str(e["tribe"])))
	if e.get("stunned", false):
		pool = pool.filter(func(o): return o.has("card") and o["frozen"] > 0)
	if e.get("infiltrated", false):
		pool = pool.filter(func(o): return o.has("card") and infiltrated(o))
	if str(e.get("name_is", "")) != "":
		pool = pool.filter(func(o): return o.has("card") and Data.CARDS[o["card"]]["n"] == str(e["name_is"]))
	if e.get("far", false):
		pool = pool.filter(func(o): return o.has("card") and _far_from_generals(o))
	if e.get("full_health", false):
		pool = pool.filter(func(o): return o.has("card") and o["dmg"] == 0)
	if e.get("fighting", false):
		pool = pool.filter(func(o): return o.has("card") and o["st"] == CR_FIGHT)
	if e.has("max_cost"):
		pool = pool.filter(func(o): return o.has("card") and int(Data.CARDS[o["card"]]["cost"]) <= int(e["max_cost"]))
	if _dspell:
		pool = pool.filter(func(o): return not (o.has("card") and o["own"] != i and (has_kw(o, Data.KW_HEXPROOF) or _judged(o))))
	if pool.is_empty():
		return []
	if e.get("random", false):
		return [pool[FMath.hash2(s["frame"] + salt, 9311 + c["id"]) % pool.size()]]
	# The closest one.
	var best: Dictionary = pool[0]
	for o in pool:
		if FMath.dist2(c["x"], c["y"], o["x"], o["y"]) < FMath.dist2(c["x"], c["y"], best["x"], best["y"]):
			best = o
	return [best]


## Where a Duelyst summon / copy appears for player i: "here" (c's spot), "near" (beside c),
## "near_wiz" (beside the wizard), "random" (anywhere on i's half), "corner" (a corner of it).
func _duelyst_spot(i: int, c: Dictionary, where: String, salt: int) -> Array:
	var h := FMath.hash2(s["frame"] + salt * 31, 5171 + c["id"])
	var half := Data.ARENA_W / 2
	var x0: int = 40 if i == 0 else half + 40
	match where:
		"here":
			return [c["x"], c["y"]]
		"near":
			return [c["x"] + ((h % 121) - 60) * ONE, c["y"] + (((h >> 8) % 121) - 60) * ONE]
		"near_wiz":
			var w: Dictionary = s["players"][i]
			return [w["x"] + ((h % 101) - 50) * ONE, w["y"] + (((h >> 8) % 101) - 50) * ONE]
		"around_foe":
			# Grandmaster Embla: the four sides of the enemy general, in turn.
			var f: Dictionary = s["players"][1 - i]
			var side: int = salt % 4
			var dx: int = [60, 0, -60, 0][side]
			var dy: int = [0, 60, 0, -60][side]
			return [clampi(f["x"] + dx * ONE, 20 * ONE, (Data.ARENA_W - 20) * ONE), clampi(f["y"] + dy * ONE, 20 * ONE, (Data.ARENA_H - 20) * ONE)]
		"corner":
			var cx: int = 50 if (h & 1) == 0 else half - 50
			if i == 1:
				cx = Data.ARENA_W - cx
			return [cx * ONE, (50 if (h & 2) == 0 else Data.ARENA_H - 50) * ONE]
	return [(x0 + h % (half - 80)) * ONE, (40 + (h >> 9) % (Data.ARENA_H - 80)) * ONE]


## A Duelyst spell (card id) cast by player i: its effects aimed from the caster (one "minion" is
## the closest one), with the pack's animation on what the first effect hits (or the caster).
func _duelyst_spell(i: int, p: Dictionary, id: int) -> void:
	var cd: Dictionary = Data.CARDS[id]
	if cd.get("bloodbound", false):
		var swap := _bb_swap(i)
		if swap >= 0:
			# Sunbreaker / Geomancer: the Bloodbound spell casts that spell instead (still Bloodbound:
			# the cooldown and Blood Surge as usual).
			p["bb_until"] = s["frame"] + Data.BLOODBOUND_COOLDOWN
			_dspell = true
			_fx(p["x"], p["y"], FX_DUELYST, swap)
			_duelyst_effects(i, {"x": p["x"], "y": p["y"], "id": -1 - i}, Data.CARDS[swap]["spell"])
			_dspell = false
			_creature_triggers(i, "surge")
			return
	var me := {"x": p["x"], "y": p["y"], "id": -1 - i}
	var effs: Array = cd["spell"]
	if effs.is_empty():
		return
	if cd.get("bloodbound", false):
		p["bb_until"] = s["frame"] + Data.BLOODBOUND_COOLDOWN
	var first: Dictionary = effs[0]
	var hit: Array = [] if str(first.get("do", "")) in ["summon", "egg", "wiz_timer", "punch"] else _duelyst_targets(i, me, str(first.get("who", "")), first, 0)
	if hit.is_empty():
		_fx(p["x"], p["y"], FX_DUELYST, id)
	for k in mini(hit.size(), 6):
		_fx(hit[k]["x"], hit[k]["y"], FX_DUELYST, id)
	_dspell = true
	_duelyst_effects(i, me, effs)
	_dspell = false
	if cd.get("bloodbound", false):
		_creature_triggers(i, "surge")  # Blood Surge.


## Whether a Duelyst spell would do anything now (so it isn't wasted; the Bot asks this too).
func _duelyst_spell_ok(i: int, p: Dictionary, cd: Dictionary) -> bool:
	if cd.get("bloodbound", false) and s["frame"] < int(p.get("bb_until", 0)):
		return false  # A Bloodbound spell was cast too recently.
	var me := {"x": p["x"], "y": p["y"], "id": -1 - i}
	for k in cd["spell"].size():
		var e: Dictionary = cd["spell"][k]
		match str(e.get("do", "")):
			"summon", "egg", "egg_random", "egg_general":
				return creatures_toward_cap(i) < max_creatures()
			"wiz_timer":
				# A timed boost (Flash Reincarnation, Eight Gates...): not again while it's still on.
				return s["frame"] >= int(p.get(str(e["key"]) + "_until", 0))
			"heal":
				# Healing the general: only worth it below full life (Sundrop Elixir).
				if str(e.get("who", "")) != "own_wiz" or p["life"] < life_cap():
					return true
				continue  # At full life: this part does nothing.
			"punch_once":
				return int(p.get("next_punch", 0)) < int(e.get("n", 0))
			"next", "enable_per":
				return true  # They stack.
			"drain", "punch", "stun_wiz", "mana_loss", "shield_wiz", "mana_gain", "enable":
				return true
			"reflect":
				return s["cr"].any(func(o): return o["own"] == i and _alive(o) and not o.has("egg_of"))
			"heal_per_friend", "wiz_flag", "foe_timer", "repair", "equip_random", "doom", "unbirth", "necrotic", "betrayal", \
					"wiz_jump", "mantra":
				return true
			"shove", "copy_stunned", "swap_self":
				if s["cr"].any(func(o): return _alive(o) and o["own"] != i):
					return true
			"ambush":
				return creatures_toward_cap(i) < max_creatures()
			"swap_pos", "flicker":
				return s["cr"].any(func(o): return o["own"] != i and _alive(o))
			"defile", "droplift":
				return s["players"][1 - i]["ench"].any(func(a): return Data.CARDS[a[0]]["fx"] == Data.FX_ARTIFACT)
			"star_fury":
				return creatures_toward_cap(i) < max_creatures()
			"obelysk_dervish":
				return s["cr"].any(func(o): return o["own"] == i and _alive(o) and str(Data.CARDS[o["card"]]["n"]).contains("Obelysk"))
			"egg_morph":
				return s["cr"].any(func(o): return _alive(o) and ((o["own"] != i and not o.has("egg_of")) or (o["own"] == i and o.has("egg_of"))))
			"pupabomb":
				return s["cr"].any(func(o): return o["own"] == i and _alive(o) and o.has("egg_of"))
			"copy_friend":
				return creatures_toward_cap(i) < max_creatures() and s["cr"].any(func(o): return o["own"] == i and _alive(o) and not o.has("egg_of"))
		if not _duelyst_targets(i, me, str(e.get("who", "")), e, k).is_empty():
			return true
	return false


## Creature c becomes card id for good, keeping its place and owner: fresh stats, no buffs, damage
## or given keywords (Aspects, Flawless Reflection).
func _transform(c: Dictionary, id: int) -> void:
	if id < 0 or not _alive(c):
		return
	c.erase("egg_of")
	c["card"] = id
	c["p"] = Data.CARDS[id]["p"]
	c["t"] = Data.CARDS[id]["t"]
	for key in ["pp", "pt", "pkw", "dmg", "grow"]:
		c[key] = 0
	c["pfly"] = false
	_clear_until_respawn(c)
	c["dshield"] = Data.has_kw(id, Data.KW_DIVINE_SHIELD)
	_fx(c["x"], c["y"], FX_SUMMON, Data.CARDS[id]["c"])


## Duelyst: frame-to-frame state the effect code passes along (not part of the game state: it's
## set and cleared within one call).
var _dspell := false  # A Duelyst spell's effects are running (spell damage bonuses, Hexproof).
var _summoned: Dictionary = {}  # The creature just cast, for "ally" effects (Surgeforger).
var _hurt_depth := 0  # How deep "whenever it takes damage" effects have set each other off.
var _heal_depth := 0


var _free_casts := 0  # How deep free casts ("put it into your action bar") have set each other off.


## Duelyst Backstab: a's extra damage on b (a creature or general) when b faces away from a.
func _backstab(a: Dictionary, _b: Dictionary) -> int:
	var n: int = int(Data.CARDS[a["card"]].get("backstab", 0)) + int(a.get("pbs", 0))
	return n if n > 0 and a.get("ambush", false) else 0


## Duelyst Airdrop (the user's version): it lands right in front of the enemy general (on our side
## of them); its portal stays where it was cast, so it re-forms there as usual.
func _airdrop(i: int, c: Dictionary) -> void:
	var foe: Dictionary = s["players"][1 - i]
	if foe["st"] == ST_DEAD:
		return
	var gap: int = _radius(c) + Data.WIZ_R * ONE + 6 * ONE
	c["x"] = foe["x"] + (-gap if i == 0 else gap)
	c["y"] = foe["y"]
	_clamp_pos(c, _radius(c) / ONE)
	c["hx"] = c["x"]
	c["hy"] = c["y"]
	c["tgt"] = -1
	c["face"] = 0 if i == 0 else 128  # Facing the enemy general.
	_fx(c["x"], c["y"], FX_SUMMON, Data.CARDS[c["card"]]["c"])


## Duelyst Backstab (the user's version): a backstabber comes in, and re-forms, at the enemy's back
## line (its portal is there) and heads for the enemy; its first blow each time deals +N.
func _to_back_line(i: int, c: Dictionary) -> void:
	var r := _radius(c)
	var me: Dictionary = s["players"][i]
	var back := r + Data.BACKLINE_MARGIN * ONE
	c["x"] = Data.ARENA_W * ONE - back if i == 0 else back
	c["y"] = clampi(me["y"], r, Data.ARENA_H * ONE - r)  # Level with our general.
	c["px"] = c["x"]
	c["py"] = c["y"]
	c["hx"] = c["x"]
	c["hy"] = c["y"]
	c["tgt"] = -1
	c["face"] = 128 if i == 0 else 0  # Facing the enemy general, from behind.
	c["ambush"] = true
	_fx(c["x"], c["y"], FX_SUMMON, Data.CARDS[c["card"]]["c"])


## Whether b (creature or general) has its back to a: a is more than a quarter turn from its facing.
func _facing_away(b: Dictionary, a: Dictionary) -> bool:
	if not b.has("face"):
		return false
	var to_a := FMath.angle_of(a["x"] - b["x"], a["y"] - b["y"])
	return absi(FMath.angle_diff(b["face"], to_a)) > 64


## A creature took fight damage: Twin Fang and its "whenever it takes damage" effects (as from
## hurt_creature, which fights don't go through).
func _fight_hurt(c: Dictionary, dmg: int) -> void:
	if dmg <= 0:
		return
	_twin_fang(c["own"])
	if Data.CARDS[c["card"]].has("on_hurt") and _hurt_depth < 8:
		_hurt_depth += 1
		_duelyst_effects(c["own"], c, Data.CARDS[c["card"]]["on_hurt"])
		_hurt_depth -= 1


## Two things (creatures or a general) swap places (Juxtaposition, Substitution).
func _swap_places(a: Dictionary, b: Dictionary) -> void:
	var ax: int = a["x"]
	var ay: int = a["y"]
	a["x"] = b["x"]
	a["y"] = b["y"]
	b["x"] = ax
	b["y"] = ay
	for t in [a, b]:
		if t.has("card"):
			t["hx"] = t["x"]
			t["hy"] = t["y"]
			t["tgt"] = -1
		_fx(t["x"], t["y"], FX_SUMMON, -1)


## Duelyst Zeal: creature c is near its own general.
func zealous(c: Dictionary) -> bool:
	if not c.has("card"):
		return false
	var w: Dictionary = s["players"][c["own"]]
	var r := Data.NEAR_RANGE * ONE
	return w["st"] != ST_DEAD and FMath.dist2(w["x"], w["y"], c["x"], c["y"]) <= r * r


## How many of player i's creatures in play have card field `key` (summed), for auras.
func _aura_count(i: int, key: String) -> int:
	var n := 0
	for o in s["cr"]:
		if o["own"] == i and _alive(o):
			n += int(Data.CARDS[o["card"]].get(key, 0))
	return n


## Duelyst attack bonuses: Zeal, full health (Decorated Enlistee), Sol Pontiff's Golems, Fireblaze
## Obelysk's Dervishes.
func _duelyst_pow(c: Dictionary) -> int:
	var cd: Dictionary = Data.CARDS[c["card"]]
	if not cd.get("duelyst", false):
		return 0
	var n := 0
	if cd.has("zeal_pow") and zealous(c):
		n += int(cd["zeal_pow"])
	if cd.has("full_pow") and c["dmg"] == 0:
		n += int(cd["full_pow"])
	n += ench_field(c["own"], "chakram")  # Furor Chakram.
	if cd.has("home_pow") and on_own_side(c["own"], c["x"]):
		n += int(cd["home_pow"])  # Home Ground: stronger on its own half.
	var gw: Dictionary = s["players"][c["own"]]
	if ench_field(c["own"], "pavise") > 0 and FMath.dist2(gw["x"], gw["y"], c["x"], c["y"]) <= (Data.NEAR_RANGE * ONE) * (Data.NEAR_RANGE * ONE):
		n += ench_field(c["own"], "pavise")  # Sunbond Pavise.
	if Data.has_type(c["card"], "Golem"):
		for o in s["cr"]:
			if o["own"] == c["own"] and _alive(o) and Data.CARDS[o["card"]].has("zeal_golems") and zealous(o):
				n += int(Data.CARDS[o["card"]]["zeal_golems"])
	if Data.has_type(c["card"], "Dervish"):
		n += _aura_count(c["own"], "dervish_p")
	return n


## Not near either general (Sky Burial, Decimate).
func _far_from_generals(o: Dictionary) -> bool:
	var r := Data.NEAR_RANGE * ONE
	for w in s["players"]:
		if FMath.dist2(w["x"], w["y"], o["x"], o["y"]) <= r * r:
			return false
	return true


## A Duelyst heal went off: "whenever anything is healed" creatures and artifacts, both sides.
func _healed() -> void:
	s["heal_at"] = s["frame"]
	if _heal_depth > 0:
		return
	_heal_depth += 1
	for o in s["cr"].duplicate():
		if _alive(o) and Data.CARDS[o["card"]].has("on_heal"):
			_duelyst_effects(o["own"], o, Data.CARDS[o["card"]]["on_heal"])
	for i in 2:
		_artifact_effects(i, "on_heal")  # Gold Vitriol.
	_heal_depth -= 1


## A creature died: "Deathwatch" creatures (and ones given it) go off; Soul Grimwar grows.
func _deathwatch(dead: Dictionary) -> void:
	var owner: int = dead["town"] if dead.get("town", -1) >= 0 else dead["own"]
	if next_stacks(s["players"][owner], "dreams") > 0:
		_enable(owner)  # Dance of Dreams.
	for o in s["cr"].duplicate():
		if o == dead or not _alive(o):
			continue
		if Data.CARDS[o["card"]].has("deathwatch"):
			_duelyst_effects(o["own"], o, Data.CARDS[o["card"]]["deathwatch"])
		if o.has("gwatch"):
			_duelyst_effects(o["own"], o, o["gwatch"])
	for i in 2:
		var g := ench_field(i, "grimwar")
		if g > 0:
			s["players"][i]["twin_fang"] = int(s["players"][i].get("twin_fang", 0)) + g


## Player p equips Duelyst artifact card id (Wind Striker, Oserix, Droplift...): as if cast.
func _equip(p: Dictionary, id: int) -> void:
	if p["ench"].any(func(e): return e[0] == id):
		return  # Only one of each artifact.
	var arts: Array = p["ench"].filter(func(e): return Data.CARDS[e[0]]["fx"] == Data.FX_ARTIFACT)
	if arts.size() >= Data.DUELYST_ARTIFACTS:
		p["graveyard"].append(arts[0][0])
		p["ench"].erase(arts[0])
	_enchant(p, id)
	_fx(p["x"], p["y"], FX_ORB, Data.CARDS[id]["c"])


## Player i's punch damage right now (as _melee works it out, before doubling).
func punch_damage(i: int) -> int:
	var p: Dictionary = s["players"][i]
	var arts: int = p["ench"].filter(func(e): return Data.CARDS[e[0]]["fx"] == Data.FX_ARTIFACT).size()
	var prophets := _aura_count(1 - i, "skullprophet")  # The enemy's Skullprophet: 1 less.
	return maxi(1, -prophets + Data.ATTACK_DAMAGE + item_amount(i, Data.FX_WEAPON) + int(p.get("punch_bonus", 0)) + ench_field(i, "atk") \
		+ int(p.get("twin_fang", 0)) + int(p.get("next_punch", 0)) + (2 if s["frame"] < int(p.get("falcius_until", 0)) else 0) \
		+ (2 * arts if s["frame"] < int(p.get("tears_until", 0)) else 0))


## Duelyst: creature c of player i's was just cast: Opening Gambit; Bond (another of its tribe of
## ours is in play); and each enemy Rizen leaves an Egg of itself by it.
func _duelyst_summoned(i: int, c: Dictionary) -> void:
	var cd: Dictionary = Data.CARDS[c["card"]]
	_sentinel_check(1 - i, "summon", c)  # The enemy's "Minion summoned" Sentinels.
	if not _alive(c):
		return
	if cd.has("sentinel_id"):
		# Sentinel: in disguise as a 3/3 Watchful Sentinel until its condition is met.
		c["sent_of"] = c["card"]
		c["card"] = int(cd["sentinel_id"])
		c["p"] = Data.CARDS[c["card"]]["p"]
		c["t"] = Data.CARDS[c["card"]]["t"]
		c["dshield"] = false
		return
	var waltz := next_stacks(s["players"][i], "waltz")
	if int(cd.get("backstab", 0)) > 0 and waltz > 0:
		_use_next(s["players"][i], "waltz")  # Shadow Waltz: +1/+1 a stack, used up on this one.
		c["pp"] = c.get("pp", 0) + waltz
		c["pt"] = c.get("pt", 0) + waltz
	if int(cd.get("backstab", 0)) > 0 or int(cd.get("infiltrate", 0)) > 0 or int(cd.get("airdrop", 0)) > 0 \
			or s["frame"] < int(s["players"][i].get("rift_until", 0)):
		_to_back_line(i, c)  # Backstab / Infiltrate / Airdrop (or Aerial Rift): the enemy's back line.
	if cd.get("og", []).any(func(e): return str(e.get("do", "")) == "fight"):
		_to_foe(i, c)  # Lavaslasher: it appears right in front of the enemy it fights.
	if cd.has("og"):
		_duelyst_effects(i, c, cd["og"])
	if _alive(c) and s["cr"].any(func(o): return o != c and o["own"] == i and _alive(o) and Data.CARDS[o["card"]].get("kujata", 0) > 0):
		hurt_creature(c, 1, -1, i)  # Kujata: what you cast comes in hurt.
	var pl: Dictionary = s["players"][i]
	if pl.get("call_to_arms", false) and _alive(c):
		c["pp"] = c.get("pp", 0) + 3  # Call to Arms.
		c["pt"] = c.get("pt", 0) + 3
	_use_next(pl, "devourer")  # Arcane Devourer / Darkfire Sacrifice: used up on this one.
	_use_next(pl, "darkfire")
	var flash := next_stacks(pl, "flash")
	if flash > 0:
		_use_next(pl, "flash")  # Flash Reincarnation: 2 damage a stack, used up on this one.
		if _alive(c):
			hurt_creature(c, 2 * flash, -1, i)
	if cd.has("bond") and not cd.get("types", []).is_empty():
		var tribe: String = cd["types"][0]
		if s["cr"].any(func(o): return o != c and o["own"] == i and _alive(o) and Data.has_type(o["card"], tribe)):
			_duelyst_effects(i, c, cd["bond"])
	for o in s["cr"].duplicate():
		var ocd: Dictionary = Data.CARDS[o["card"]]
		if o != c and o["own"] == i and _alive(o) and ocd.has("ally") \
				and (str(ocd.get("ally_tribe", "")) == "" or Data.has_type(c["card"], str(ocd["ally_tribe"]))) \
				and (not ocd.has("ally_max_p") or _power(c) <= int(ocd["ally_max_p"])) \
				and (not ocd.has("ally_near") or FMath.dist2(o["x"], o["y"], c["x"], c["y"]) <= (Data.NEAR_RANGE * ONE) * (Data.NEAR_RANGE * ONE)):
			_summoned = c
			_duelyst_effects(i, o, ocd["ally"])  # Borean Bear, Voice of the Wind, Auroara, Surgeforger.
			_summoned = {}
	for o in s["cr"].duplicate():
		if o["own"] != i and _alive(o) and Data.CARDS[o["card"]].get("rizen", 0) > 0:
			var at := _duelyst_spot(o["own"], o, "near", 13)
			_spawn_egg(o["card"], o["own"], at[0], at[1])


## Creature c (player i's, just cast) moves to just in front of the closest enemy creature, on our
## side of it; its portal stays where it was cast. No enemy creature: it stays put.
func _to_foe(i: int, c: Dictionary) -> void:
	var foes: Array = s["cr"].filter(func(o): return o["own"] != i and _alive(o) and not o.has("egg_of"))
	if foes.is_empty():
		foes = s["cr"].filter(func(o): return o["own"] != i and _alive(o))
	if foes.is_empty():
		return
	var best: Dictionary = foes[0]
	for o in foes:
		if FMath.dist2(c["x"], c["y"], o["x"], o["y"]) < FMath.dist2(c["x"], c["y"], best["x"], best["y"]):
			best = o
	var gap: int = _radius(c) + _radius(best)
	c["x"] = best["x"] + (-gap if i == 0 else gap)
	c["y"] = best["y"]
	_clamp_pos(c, _radius(c) / ONE)
	c["hx"] = c["x"]
	c["hy"] = c["y"]
	_fx(c["x"], c["y"], FX_SUMMON, Data.CARDS[c["card"]]["c"])


## Player i's creatures with an effect list under `key` ("surge", "on_spell") run it.
func _creature_triggers(i: int, key: String) -> void:
	for o in s["cr"].duplicate():
		if o["own"] == i and _alive(o) and Data.CARDS[o["card"]].has(key):
			_duelyst_effects(i, o, Data.CARDS[o["card"]][key])


## Rebirth: creature c turns into an Egg where it is (0/1, doesn't move, buffs gone) that hatches
## back into it after Data.EGG_FRAMES. Under a new id, so fights and shots let go of it.
func _make_egg(c: Dictionary) -> void:
	c["egg_of"] = c["card"]
	c["card"] = Data.EGG_ID
	c["id"] = s["next_id"]
	s["next_id"] += 1
	c["p"] = 0
	c["t"] = 1
	c["pp"] = 0
	c["pt"] = 0
	c["dmg"] = 0
	c["grow"] = 0
	c["dshield"] = false
	c["tgt"] = -1
	c["foe"] = -1
	c["chase"] = false
	c["hx"] = c["x"]
	c["hy"] = c["y"]
	_clear_until_respawn(c)
	c["st"] = CR_FORM
	c["st_t"] = 0
	c["form"] = 20
	c["egg_t"] = s["frame"] + Data.EGG_FRAMES
	_fx(c["x"], c["y"], FX_SUMMON, Data.MAGMAR)


## A new Egg of card `of` for player own at (x, y).
func _spawn_egg(of: int, own: int, x: int, y: int) -> void:
	if Data.EGG_ID < 0:
		return
	_spawn_creature(Data.EGG_ID, own, x, y, 0 if own == 0 else 128, y)
	var egg: Dictionary = s["cr"].back()
	egg["egg_of"] = of
	egg["egg_t"] = s["frame"] + Data.EGG_FRAMES
	egg["hx"] = egg["x"]
	egg["hy"] = egg["y"]


## An Egg hatches into what it holds, where it is (Dreadnought: +N/+N for good).
func _hatch(c: Dictionary) -> void:
	var id: int = c["egg_of"]
	c.erase("egg_of")
	c["card"] = id
	var st := summon_stats(c["own"], id)
	c["p"] = st[0]
	c["t"] = st[1]
	if c.get("gen_copy", false):
		# Valknu's Seal: our general's punch damage and life as they are right now.
		var gp: Dictionary = s["players"][c["own"]]
		var temp: int = int(gp.get("next_punch", 0)) + (2 if s["frame"] < int(gp.get("falcius_until", 0)) else 0) \
			+ (2 * gp["ench"].filter(func(a): return Data.CARDS[a[0]]["fx"] == Data.FX_ARTIFACT).size() if s["frame"] < int(gp.get("tears_until", 0)) else 0)
		# Half our general's stats (at least 1): its lasting punch damage and its life.
		var half_now: int = maxi(1, punch_damage(c["own"]) / 2)  # Half the punch right now.
		c["p"] = mini(half_now, maxi(1, (punch_damage(c["own"]) - temp) / 2))
		c["tpow"] = c.get("tpow", 0) + half_now - c["p"]  # The part from a passing boost: only until it respawns.
		c["t"] = maxi(1, int(gp["life"]) / 2)
		c.erase("gen_copy")
	c["dmg"] = 0
	c["dshield"] = Data.has_kw(id, Data.KW_DIVINE_SHIELD)
	for o in s["cr"]:
		if o["own"] == c["own"] and _alive(o) and o != c:
			var d: int = Data.CARDS[o["card"]].get("dread", 0)
			c["pp"] = c.get("pp", 0) + d
			c["pt"] = c.get("pt", 0) + d
	var bonus: int = int(c.get("egg_bonus", 0))
	if bonus > 0:
		c["pp"] = c.get("pp", 0) + bonus
		c["pt"] = c.get("pt", 0) + bonus
	c.erase("egg_bonus")
	c["st"] = CR_FORM
	c["st_t"] = 0
	c["form"] = Data.REFORM_FRAMES
	_fx(c["x"], c["y"], FX_SUMMON, Data.CARDS[id]["c"])


## Duelyst artifacts: each loses 1 durability when its wizard takes damage, and breaks at 0.
func _wear_artifacts(p: Dictionary) -> void:
	var blocked: bool = int(p.get("guard_hit", -1)) == s["frame"]
	for e in p["ench"].duplicate():
		if Data.CARDS[e[0]]["fx"] == Data.FX_ARTIFACT:
			if blocked and Data.CARDS[e[0]].get("wear_guard", false):
				continue  # (A blocked hit already cost the Book of Tranquility its 1.)
			_wear_artifact(p, e)
	if ench_field(s["players"].find(p), "twin") + ench_field(s["players"].find(p), "grimwar") <= 0:
		p["twin_fang"] = 0  # What Twin Fang / Soul Grimwar built up goes with them.


## Player p's artifacts that also wear when they guard a hit ("wear_guard") or land a punch
## ("wear_punch"): the Book of Tranquility (the user's, 2026-11-27).
func _wear_artifacts_on(p: Dictionary, key: String) -> void:
	for e in p["ench"].duplicate():
		if Data.CARDS[e[0]]["fx"] == Data.FX_ARTIFACT and Data.CARDS[e[0]].get(key, false):
			_wear_artifact(p, e)


## Artifact entry e of player p loses 1 durability; at 0 it breaks (and whatever its breaking does).
func _wear_artifact(p: Dictionary, e: Array) -> void:
	e[2] -= 1
	if e[2] <= 0:
		p["ench"].erase(e)
		p["graveyard"].append(e[0])  # Broken.
		_fx(p["x"], p["y"], FX_BURN, -1)
		if Data.CARDS[e[0]].has("breaks_id") and not e[0] in p["broke"]:
			p["broke"].append(e[0])  # The Book of Tranquility: its slot is the placeholder now.
		for kn in Data.CARDS[e[0]].get("breaks_book", []):
			# The Book of Tranquility breaking: its High Kings join the spell book's enchantment page
			# (cast for their cost; legendary, so each once a game).
			var kid := Data.card_id_any(str(kn))
			var pg: Array = p["book"][Data.ENCHANTMENT]
			if kid >= 0 and not kid in pg and pg.size() < Data.SLOTS * Data.PAGES:
				pg.append(kid)
		if Data.CARDS[e[0]].has("on_break"):
			var bi: int = s["players"].find(p)
			_duelyst_effects(bi, {"x": p["x"], "y": p["y"], "id": -1 - bi}, Data.CARDS[e[0]]["on_break"])  # The Releaser.


## Twin Fang: player i's creature or general took damage, so i's punches get +2 more (while it lasts).
func _twin_fang(i: int) -> void:
	var n := ench_field(i, "twin")
	if n > 0:
		s["players"][i]["twin_fang"] = int(s["players"][i].get("twin_fang", 0)) + n


## Player i's artifacts' effect lists under `key` ("on_hit", "on_spell"), run from the wizard.
func _artifact_effects(i: int, key: String, at := {}) -> void:
	var p: Dictionary = s["players"][i]
	for e in p["ench"].duplicate():
		var effs: Array = Data.CARDS[e[0]].get(key, [])
		if not effs.is_empty():
			var anchor := {"x": p["x"], "y": p["y"], "id": -1 - i} if at.is_empty() else {"x": at["x"], "y": at["y"], "id": -1 - i}
			_duelyst_effects(i, anchor, effs)


## An enemy creature player i's punch just hit: Winterblade stuns it, Hexblade drops it to 1 attack
## (until it respawns).
func _artifact_punch(i: int, c: Dictionary) -> void:
	if ench_field(i, "dredge") > 0:
		# The Dredger: the creature we punched lands at a random spot on our half.
		var at := _duelyst_spot(i, c, "random", 29)
		_fx(c["x"], c["y"], FX_VANISH, Data.CARDS[c["card"]]["c"])
		c["x"] = at[0]
		c["y"] = at[1]
		c["hx"] = at[0]
		c["hy"] = at[1]
		c["tgt"] = -1
		_fx(c["x"], c["y"], FX_SUMMON, Data.CARDS[c["card"]]["c"])
	if ench_field(i, "stun_hit") > 0:
		c["frozen"] = maxi(c["frozen"], Data.FREEZE_CREATURES)
		_fx(c["x"], c["y"], FX_FREEZE, -1)
	if ench_field(i, "hex_hit") > 0 and _power(c) > 1:
		c["tpow"] = c.get("tpow", 0) - (_power(c) - 1)


## Skywind Glaives: +N attack to its owner's creatures near the owner.
func _glaives(c: Dictionary) -> int:
	var n := ench_field(c["own"], "aura_atk")
	if n <= 0:
		return 0
	var w: Dictionary = s["players"][c["own"]]
	var r := Data.NEAR_RANGE * ONE
	return n if FMath.dist2(w["x"], w["y"], c["x"], c["y"]) <= r * r else 0


## Ink Shield: wizard i takes an unguarded hit of dmg. If they have one up (and working), it prevents
## all of it, goes to the graveyard, and leaves dmg 2/1 flying Inkling tokens around them.
func _ink_shield(i: int, p: Dictionary, dmg: int) -> bool:
	for j in p["ench"].size():
		var e: Array = p["ench"][j]
		if Data.CARDS[e[0]]["fx"] != Data.FX_INK_SHIELD or ench_off(i, e):
			continue
		var tok := Data.card_id_any(Data.CARDS[e[0]]["token_card"])
		_fx(p["x"], p["y"], FX_BLOCK, Data.BLACK)
		_dispel(i, j)
		if tok < 0:
			return true
		var face: int = 0 if i == 0 else 128
		var back: int = -1 if i == 0 else 1
		for k in dmg:
			# Rings of up to 6 around the wizard, a bit toward their own side.
			var ring: int = k / 6
			var a: int = (k % 6) * 43 + ring * 21
			var d: int = (50 + ring * 30) * ONE
			var x: int = p["x"] + back * 20 * ONE + FMath.cos_a(a) * d / TRIG
			var y: int = p["y"] + FMath.sin_a(a) * d / TRIG
			_spawn_creature(tok, i, x, y, face, y)
		return true
	return false


## Living Hive / Dwarvish Dragoon hit the enemy wizard for n: n 1/1 tokens (its "token_card": Insects,
## Dwarven Cavalry) appear behind its portal (further
## back on the x axis, spread up and down), each with its own portal where it appears.
func _hive_tokens(c: Dictionary, n: int) -> void:
	var insect := Data.card_id_any(Data.CARDS[c["card"]].get("token_card", "Insect"))
	if insect < 0:
		return
	var back: int = -1 if c["own"] == 0 else 1
	for k in n:
		var x: int = c["px"] + back * (60 + (k / 3) * 34) * ONE
		var y: int = c["py"] + ((k % 3) - 1) * 44 * ONE + ((k / 3) % 2) * 22 * ONE
		_spawn_creature(insect, c["own"], x, y, 0 if c["own"] == 0 else 128, y)


## Picks what to fight: the nearest enemy creature near it that it can reach, else the enemy
## wizard (tgt -1). Unblockable creatures always go for the wizard.
func _retarget(c: Dictionary) -> void:
	var cur := find_creature(c["tgt"]) if c["tgt"] >= 0 else {}
	var stale: bool = c["tgt"] >= 0 and (cur.is_empty() or not _alive(cur))
	if not stale and (s["frame"] + c["id"]) % Data.RETARGET != 0:
		return
	var cd: Dictionary = Data.CARDS[c["card"]]
	c["tgt"] = -1
	# Unblockable, or a trampler chasing the wizard after a kill: straight for the wizard.
	if has_kw(c, Data.KW_UNBLOCKABLE) or c.get("chase", false):
		return
	# Frenzy: the enemy's backliners first (the closest one it can fight).
	c["frenzy_tgt"] = -1
	if has_frenzy(c):
		var fd := -1
		for o in s["cr"]:
			if o["own"] != c["own"] and _alive(o) and role_of(o) == Data.BACKLINE and _can_fight(c, o):
				var d := FMath.dist2(c["x"], c["y"], o["x"], o["y"])
				if fd < 0 or d < fd:
					fd = d
					c["tgt"] = o["id"]
		if c["tgt"] >= 0:
			c["frenzy_tgt"] = c["tgt"]
			return
	# Provoke: an enemy provoker comes before everything, wherever it is.
	for o in s["cr"]:
		if o["own"] != c["own"] and _alive(o) and has_kw(o, Data.KW_PROVOKE) and _can_fight(c, o):
			c["tgt"] = o["id"]
			return
	# Taunt: an enemy taunter within twice the usual range comes first.
	var taunt_d := Data.AGGRO * 2 * ONE
	taunt_d *= taunt_d
	for o in s["cr"]:
		if o["own"] == c["own"] or not _alive(o) or not has_kw(o, Data.KW_TAUNT):
			continue
		if not _can_fight(c, o):
			continue
		var d := FMath.dist2(c["x"], c["y"], o["x"], o["y"])
		if d < taunt_d:
			taunt_d = d
			c["tgt"] = o["id"]
	if c["tgt"] >= 0:
		return
	var best_d := Data.AGGRO * ONE
	best_d *= best_d
	for o in s["cr"]:
		if o["own"] == c["own"] or not _alive(o):
			continue
		if not _can_fight(c, o):
			continue
		var d := FMath.dist2(c["x"], c["y"], o["x"], o["y"])
		if d < best_d:
			best_d = d
			c["tgt"] = o["id"]


## [x, y, radius] of the current target, or [] if there's nothing to go for.
func _target_pos(c: Dictionary) -> Array:
	if c["tgt"] < 0:
		var w: Dictionary = s["players"][1 - int(c["own"])]
		if w["st"] == ST_DEAD or _aura_count(1 - int(c["own"]), "guard_gen") > 0:
			return []  # Dead, or guarded by Matron Elveiti.
		return [w["x"], w["y"], Data.WIZ_R * ONE]
	var o := find_creature(c["tgt"])
	if o.is_empty() or not _alive(o) or _busy(o, c):
		c["tgt"] = -1  # Gone, or now fighting something else.
		return _target_pos(c)
	return [o["x"], o["y"], _radius(o)]


## How close (centre to centre) a melee creature has to be to leap at the enemy wizard: as far as
## a wizard's punch reaches it, so anything a wizard can punch can come at them.
func leap_range(c: Dictionary) -> int:
	return _radius(c) + Data.ATTACK_REACH * ONE


func _reach(c: Dictionary, target_r: int) -> int:
	if Data.CARDS[c["card"]]["fx"] == Data.FX_RANGED:
		return (Data.BACKLINE_RANGE if role_of(c) == Data.BACKLINE else Data.RANGED_RANGE) * ONE
	var extra: int = 8 if role_of(c) == Data.ATTACKER else Data.GUARD_REACH
	return _radius(c) + target_r + extra * ONE


# --- Shots ---

func _tick_shots() -> void:
	var shots: Array = s["shots"]
	for j in range(shots.size() - 1, -1, -1):
		var sh: Dictionary = shots[j]
		if sh.get("wait", 0) > 0:
			# Not launched yet: it waits on its caster's hands.
			sh["wait"] -= 1
			var cp: Dictionary = s["players"][sh["own"]]
			sh["x"] = cp["x"]
			sh["y"] = cp["y"] - 10 * ONE
			continue
		sh["age"] += 1
		# Its target: a creature (if that one's gone, the closest thing that still fits its tags),
		# or a wizard.
		var c := find_creature(sh["tgt"]) if sh["tgt"] >= 0 else {}
		if sh["tgt"] >= 0 and (c.is_empty() or not _alive(c)):
			var aim: int = sh.get("aim", Data.T_ENEMY | Data.T_CLOSEST) & ~(Data.T_ALL | Data.T_NEAR | Data.T_FARTHEST)
			var next := targets(sh["own"], sh["x"], sh["y"], aim | Data.T_CLOSEST)
			sh["tgt"] = next[0] if not next.is_empty() else TARGET_ENEMY_WIZARD
			c = find_creature(sh["tgt"]) if sh["tgt"] >= 0 else {}
		var foe: int = sh["own"] if sh["tgt"] == TARGET_OWN_WIZARD else 1 - int(sh["own"])
		var w: Dictionary = s["players"][foe]
		if sh["tgt"] < 0 and w["st"] == ST_DEAD:
			shots.remove_at(j)
			continue
		var tx: int = c["x"] if not c.is_empty() else w["x"]
		var ty: int = c["y"] if not c.is_empty() else w["y"]
		var u := FMath.unit(tx - sh["x"], ty - sh["y"])
		sh["vx"] = u[0] * sh["speed"] / TRIG
		sh["vy"] = u[1] * sh["speed"] / TRIG
		sh["x"] += sh["vx"]
		sh["y"] += sh["vy"]
		var r: int = (16 if sh["kind"] == SHOT_FIREBALL else 8) * ONE
		var tr: int = _radius(c) if not c.is_empty() else Data.WIZ_R * ONE
		if not FMath.circles_touch(sh["x"], sh["y"], r + sh["speed"], tx, ty, tr):
			continue
		if c.is_empty():
			var before: int = w["life"]
			var shooter := find_creature(sh["src"]) if sh.has("src") else {}
			var bonus: int = clampi(shooter["p"], 0, sh["dmg"]) if not shooter.is_empty() else 0
			hurt_wizard(foe, sh["dmg"], sh["x"] - sh["vx"] * 4, sh["y"] - sh["vy"] * 4, not sh.get("unblockable", false), true, bonus,
					sh.get("src", -1), -1 if sh.has("src") else int(sh["own"]))
			if sh.has("src"):
				_lifesteal(find_creature(sh["src"]), before - w["life"])
				_no_mercy(foe, find_creature(sh["src"]), before - w["life"])
		else:
			if not sh.has("src") and _retro(c, int(sh["own"])):
				shots.remove_at(j)  # A spell's bolt, and Cowardice sent its target back.
				continue
			_sorcery_now = sh.get("sorc", false)
			_spell_colors = sh.get("cols", [])
			var dealt := hurt_creature(c, sh["dmg"], sh.get("src", -1), -1 if sh.has("src") else int(sh["own"]))
			if not sh.has("src"):
				_stagger(c)  # A spell's shot: it reacts.
			_sorcery_now = false
			_spell_colors = []
			if sh.has("src"):
				_lifesteal(find_creature(sh["src"]), dealt)
		if sh["kind"] == SHOT_FIREBALL:
			_sorcery_now = sh.get("sorc", false)
			_spell_colors = sh.get("cols", [])
			_explode(sh)
			_sorcery_now = false
			_spell_colors = []
		shots.remove_at(j)


func _explode(sh: Dictionary) -> void:
	_fx(sh["x"], sh["y"], FX_BOOM, Data.RED)
	var r := Data.FIREBALL_SPLASH * ONE
	var foe := 1 - int(sh["own"])
	for c in s["cr"].duplicate():
		if c["own"] == foe and _alive(c) and FMath.dist2(sh["x"], sh["y"], c["x"], c["y"]) <= r * r:
			hurt_creature(c, Data.FIREBALL_SPLASH_DMG, -1, int(sh["own"]))
			_stagger(c)
	var w: Dictionary = s["players"][foe]
	if FMath.dist2(sh["x"], sh["y"], w["x"], w["y"]) <= r * r and w["hurt"] < 12:
		hurt_wizard(foe, Data.FIREBALL_SPLASH_DMG, sh["x"], sh["y"], true, false, 0, -1, int(sh["own"]))


# --- Mana crystals ---

## Picking up your crystal: the next mana line in pick order gets +1 maximum and +1 mana; the next
## crystal comes 3 s later than the last. The enemy can steal it (crossing onto your half, which
## burns): they get the crystal, and you don't lose yours, a new one appears after the same wait,
## without your count going up.
func _tick_crystal(i: int, p: Dictionary) -> void:
	if p["crystal"].is_empty():
		if p["crystals"] >= crystals_max(p):
			return
		p["crystal_t"] -= 1
		if p["crystal_t"] <= 0:
			# [x, y, the line it feeds, punched yet]: the colour after the last one taken.
			p["crystal"] = _crystal_spot(i, p["crystals"]) + [_free_line(p, next_line(p)), 0]
			_fx(p["crystal"][0], p["crystal"][1], FX_SUMMON, -1)
		return
	var r := (Data.CRYSTAL_PICKUP + Data.WIZ_R) * ONE
	var ck: int = int(p["crystal"][2]) if p["crystal"].size() > 2 else _free_line(p, next_line(p))
	if p["st"] != ST_DEAD and ck != feat_line(p) and FMath.dist2(p["x"], p["y"], p["crystal"][0], p["crystal"][1]) <= r * r:
		_fx(p["crystal"][0], p["crystal"][1], FX_ORB, -1)
		_gain_crystal(p, int(p["crystal"][2]) if p["crystal"].size() > 2 else -1)
		_enable(i)  # Enabling: picking up a large crystal enables a random card.
		p["crystal"] = []
		p["crystal_t"] = Data.CRYSTAL_STEP * p["crystals"]
		return
	var o: Dictionary = s["players"][1 - i]
	if o["st"] != ST_DEAD and _free_line(o, next_line(o)) != feat_line(o) and FMath.dist2(o["x"], o["y"], p["crystal"][0], p["crystal"][1]) <= r * r:
		# Stolen.
		_fx(p["crystal"][0], p["crystal"][1], FX_ORB, -1)
		_gain_crystal(o)
		_enable(1 - i)
		p["crystal"] = []
		p["crystal_t"] = Data.CRYSTAL_STEP * (p["crystals"] + 1)


## Wizard p takes a large crystal: line k (else the next line due) gets +1 maximum and +1 mana, and
## the next crystal will be the colour after it.
func _gain_crystal(p: Dictionary, k := -1) -> void:
	if k < 0 or k >= p["lines"].size():
		k = _free_line(p, next_line(p))
	if k == feat_line(p):
		return  # Irencrag Feat: no crystals for that colour while it lasts.
	p["max_mana"][k] = mini(p["max_mana"][k] + 1, line_cap(p))
	p["mana"][k] = mini(p["mana"][k] + 1, line_cap(p))
	p["crystals"] += 1
	p["next_line"] = (k + 1) % p["lines"].size()


## Irencrag Feat goes off: its line (red) up by v to its maximum; for Data.FEAT_FRAMES one more spell,
## no refill or crystals for that line, then it drops back to what it was now.
## p["feat"] = [frames left, line, mana to drop back to, spells left].
func _feat(p: Dictionary, cd: Dictionary) -> void:
	var k := line_of(p, cd["c"])
	if k < 0:
		return
	p["feat"] = [Data.FEAT_FRAMES, k, int(p["mana"][k]), 1]
	p["mana"][k] = maxi(p["mana"][k], mini(p["mana"][k] + int(cd["v"]), p["max_mana"][k]))
	p["mana_t"][k] = 0
	_fx(p["x"], p["y"], FX_ORB, cd["c"])


## The line Irencrag Feat has locked for player p, or -1.
static func feat_line(p: Dictionary) -> int:
	var ft: Array = p.get("feat", [])
	return int(ft[1]) if not ft.is_empty() and int(ft[0]) > 0 else -1


func _tick_feat(p: Dictionary) -> void:
	var ft: Array = p.get("feat", [])
	if ft.is_empty():
		return
	ft[0] = int(ft[0]) - 1
	if int(ft[0]) <= 0:
		var k: int = ft[1]
		p["mana"][k] = mini(p["mana"][k], int(ft[2]))  # The extra is gone.
		p["mana_t"][k] = 0
		p["feat"] = []


## Creature c was hit by a spell (buff or damage): it stands still for Data.SPELL_STAGGER frames.
static func _stagger(c: Dictionary) -> void:
	c["stagger"] = Data.SPELL_STAGGER


## What a spell could change on each creature (id -> its numbers), to see what it touched.
func _spell_marks() -> Dictionary:
	var m := {}
	for c in s["cr"]:
		if _alive(c):
			m[c["id"]] = [c["dmg"], c.get("tbuff", 0), c.get("tpow", 0), c.get("ttough", 0), c.get("tkw", 0),
				c.get("trole", -1), c.get("tregen", 0), c.get("pp", 0), c.get("pt", 0), c.get("ctr", 0),
				c.get("focus", 0), c.get("perm", 0), c.get("tfly", false), c.get("tinv", false), c["p"], c["t"],
				c["frozen"], c.get("tspells", []).size()]
	return m


## Every creature still here whose numbers a spell just changed reacts (_stagger).
func _stagger_changed(before: Dictionary) -> void:
	var now := _spell_marks()
	for c in s["cr"]:
		if before.has(c["id"]) and now.has(c["id"]) and before[c["id"]] != now[c["id"]]:
			_stagger(c)


## True if creature card id counts as colour col for an effect. A Shapeshifter is every colour when
## that helps it (Bad Moon, Ember Maw, being spared by "non-black" or "not black" effects) and none
## when it would hurt it (the user's rule, 2026-11-27): pass helps = whether being col is good for it.
static func color_is(id: int, col: int, helps: bool) -> bool:
	if "Shapeshifter" in Data.CARDS[id].get("types", []):
		return helps
	return Data.CARDS[id]["c"] == col


## Counters (the user's, 2026-11-27): +1/+1 counters on creature c (n < 0 for -1/-1 ones). They're
## part of the creature for good: respawns and regenerating keep them, and they aren't spells (the
## one-copy rule doesn't touch them). c["ctr"] is the net count.
static func add_counters(c: Dictionary, n: int) -> void:
	if n != 0:
		c["ctr"] = int(c.get("ctr", 0)) + n


## Plus South+ (the user's rule, 2026-11-27): a spell can be on a creature only once (until it
## respawns). Its key is the spell (a multi-spell's forms count as one) times two, plus 1 when cast
## empowered: an empowered copy can join a plain one, never a second of either. -1 elsewhere.
func _spell_key(id: int, up: bool) -> int:
	if s["mode"] != Data.MODE_SOUTH_PLUS:
		return -1
	var n := str(Data.CARDS[id]["n"])
	var plus := n.find(" +")
	if plus > 0 and Data.card_id(n.substr(0, plus)) >= 0:
		id = Data.card_id(n.substr(0, plus))  # Monstrous Growth +6 is Monstrous Growth.
	return id * 2 + (1 if up else 0)


## The key of the spell player p is resolving now (its empowered flag as cast).
func _cast_key(p: Dictionary, id: int) -> int:
	return _spell_key(id, p.get("cast_up", false))


## The key spell `id` would have if player p cast it now (for can_cast: empowered with the mana).
func _would_key(p: Dictionary, id: int) -> int:
	var cd: Dictionary = Data.CARDS[id]
	return _spell_key(id, cd.has("up_cost") and hybrid_mana(p, cd) >= int(cd["up_cost"]))


## True if spell key k is already on creature c.
static func has_spell(c: Dictionary, k: int) -> bool:
	return k >= 0 and k in c.get("tspells", [])


## Creature c now carries spell key k (until it respawns).
static func _mark_spell(c: Dictionary, k: int) -> void:
	if k < 0:
		return
	if not c.has("tspells"):
		c["tspells"] = []
	c["tspells"].append(k)


## The line player p's next large crystal is due to feed (the one after the last taken).
static func next_line(p: Dictionary) -> int:
	return int(p.get("next_line", p["crystals"])) % maxi(p["lines"].size(), 1)


## Line k, or the next one after it that can still grow (k if they're all full).
static func _free_line(p: Dictionary, k: int) -> int:
	var n: int = p["lines"].size()
	for j in n:
		var kk: int = (k + j) % n
		if p["max_mana"][kk] < line_cap(p):
			return kk
	return k


## Punching your own crystal (once): it turns to your next colour that can still grow, for
## Data.CRYSTAL_PUNCH_COST life. True if the punch went into it.
func _punch_crystal(i: int, p: Dictionary) -> bool:
	var cr: Array = p["crystal"]
	if cr.size() < 4 or int(cr[3]) != 0 or p["lines"].size() < 2:
		return false
	if not _in_arc(p, cr[0], cr[1], (Data.ATTACK_REACH + Data.CRYSTAL_PUNCH_REACH) * ONE):
		return false
	var k2 := _free_line(p, (int(cr[2]) + 1) % p["lines"].size())
	if k2 == int(cr[2]):
		return false  # Nowhere else for it to go.
	cr[2] = k2
	cr[3] = 1
	_lose_life(p, Data.CRYSTAL_PUNCH_COST)
	_fx(cr[0], cr[1], FX_WAVE, p["lines"][k2])
	_fx(p["x"], p["y"], FX_HIT, -1)
	return true


## The wind holds for a random 10-30 s, then turns to one of the other three directions; both
## wizards' Winds of Fate pages change with it.
func _tick_wind() -> void:
	if s["winds"].is_empty():
		return  # No Winds of Fate (Traditional).
	s["wind_t"] -= 1
	if s["wind_t"] <= 0:
		_turn_wind()


## The wind turns to one of the other directions now and holds for a random 10-30 s.
func _turn_wind() -> void:
	var n: int = Data.WIND_NAMES.size()
	s["wind"] = (s["wind"] + 1 + FMath.hash2(s["frame"], 5150) % (n - 1)) % n
	s["wind_t"] = _wind_time()
	s["wind_at"] = s["frame"]
	s["wind_cards"] = _wind_cards(s["wind"])
	for p in s["players"]:
		p["winds"] = s["wind_cards"].duplicate()


## The [sorcery, creature, enchantment] the Winds of Fate page offers for wind direction d (0-15),
## drawn from the two cardinals it lies between (a and the next one clockwise, b), the same for
## both wizards:
##   on a cardinal (N): all three from it;
##   one step off (NNE): at least two from the near one (N), the third 50/50 (so 50% all north);
##   halfway (NE): each 50/50, but at least one from each side (never all one wind).
func _wind_cards(d: int) -> Array:
	if s["winds"].is_empty():
		return []  # No Winds of Fate (Traditional).
	var a: int = d / 4
	var b: int = (a + 1) % 4
	var off: int = d % 4
	var h := FMath.hash2(s["frame"] + d, 7272 + s["duels"])
	var from := [a, a, a]
	match off:
		1, 3:
			var near: int = a if off == 1 else b
			var far: int = b if off == 1 else a
			from = [near, near, near]
			if h % 2 == 0:
				from[(h >> 1) % 3] = far  # The free slot came out the other way.
		2:
			# One slot sure for each side, the third 50/50: every 2-1 split, never 3-0.
			var sure_a: int = h % 3
			var sure_b: int = (sure_a + 1 + (h >> 2) % 2) % 3
			var rest: int = 3 - sure_a - sure_b
			from[sure_a] = a
			from[sure_b] = b
			from[rest] = a if (h >> 3) % 2 == 0 else b
	var out := []
	for k in 3:
		out.append(s["winds"][from[k]][k])
	return out


func _wind_time() -> int:
	return Data.WIND_MIN_FRAMES + FMath.hash2(s["frame"], 6161 + s["duels"]) % (Data.WIND_MAX_FRAMES - Data.WIND_MIN_FRAMES + 1)


## A dying creature bursts into mana shards around where it fell: [x, y, colour, frames left].
func _drop_shards(c: Dictionary) -> void:
	var cd: Dictionary = Data.CARDS[c["card"]]
	if cd.get("token", false):
		return  # Tokens leave nothing behind.
	# One per mana of its cost and of its owner's spells on it (Giant Growth, Forbidden Focus...).
	var n := maxi(1, int(cd["cost"]) + c.get("invest_t", 0) + c.get("invest", 0))
	var r := mini(Data.SHARD_SCATTER + n * 3, 75)
	for k in n:
		var h := FMath.hash2(c["id"] * 31 + k, s["frame"])
		var x: int = c["x"] / ONE + h % (2 * r + 1) - r
		var y: int = c["y"] / ONE + (h >> 9) % (2 * r + 1) - r
		x = clampi(x, 12, Data.ARENA_W - 12)
		y = clampi(y, 12, Data.ARENA_H - 12)
		# Generic, kind 0, and where it flew out from (the View draws the flight and bounce).
		s["shards"].append([x * ONE, y * ONE, Data.COLORLESS, Data.SHARD_LIFE, 0, c["x"], c["y"]])


## A mana elf's mana: n shards of colour col dropped just in front of creature c (toward the net)
## for a wizard to pick up. Each is +1 of that colour, up to the line's cap (like the elf's mana
## used to be); a wizard without that colour gets the death-shard refill instead.
func _drop_mana_shards(c: Dictionary, col: int, n: int) -> void:
	var fwd: int = 1 if c["own"] == 0 else -1
	for k in n:
		var x: int = c["x"] / ONE + fwd * 34 + (k % 3) * 10 * fwd
		var y: int = c["y"] / ONE + (k % 3 - 1) * 14 + (k / 3) * 8
		x = clampi(x, 12, Data.ARENA_W - 12)
		y = clampi(y, 12, Data.ARENA_H - 12)
		s["shards"].append([x * ONE, y * ONE, Data.COLORLESS, Data.SHARD_LIFE, 1])  # Generic too.
	_fx(c["x"], c["y"], FX_MANA, col)


## Which of p's mana lines shard sh would fill, or -1 if it's no use to them (it stays lying).
## A death shard: the emptiest line below its maximum. A mana shard (sh[4] == 1, from an elf):
## its colour's line, up to the cap; else like a death shard.
static func shard_line(p: Dictionary, sh: Array) -> int:
	if sh.size() > 4 and sh[4] == 2:
		# A placed large crystal: its colour's line (else the line the next crystal would feed),
		# if that line can still grow or fill.
		var k := line_of(p, sh[2])
		if k < 0:
			k = p["crystals"] % p["lines"].size()
		return k if p["max_mana"][k] < line_cap(p) or p["mana"][k] < line_cap(p) else -1
	if sh.size() > 4 and sh[4] == 1:
		var k := line_of(p, sh[2])
		if k >= 0 and sh[2] != Data.COLORLESS:
			return k if p["mana"][k] < p["max_mana"][k] else -1  # A coloured shard (none yet).
	return emptiest_line(p)


## Shards age away; a wizard walking over one gets its mana (see shard_line; if it's no use to
## them it stays where it is).
func _tick_shards() -> void:
	var shards: Array = s["shards"]
	for j in range(shards.size() - 1, -1, -1):
		var sh: Array = shards[j]
		var big: bool = sh.size() > 4 and sh[4] == 2
		if not big:
			sh[3] -= 1
			if sh[3] <= 0:
				shards.remove_at(j)
				continue
			if sh.size() > 6 and sh[3] > Data.SHARD_LIFE - Data.SHARD_FLY:
				continue  # Still flying out of the creature.
		for i in 2:
			var p: Dictionary = s["players"][i]
			if p["st"] == ST_DEAD:
				continue
			var r := ((Data.CRYSTAL_PICKUP if big else Data.SHARD_PICKUP) + Data.WIZ_R) * ONE
			if FMath.dist2(p["x"], p["y"], sh[0], sh[1]) > r * r:
				continue
			var k := shard_line(p, sh)
			if k >= 0 and k == feat_line(p):
				# Irencrag Feat: not into that colour. A plain shard finds another line; a coloured one
				# (or a large crystal) stays where it is.
				k = emptiest_line(p, k) if sh.size() <= 4 or (sh[4] != 2 and (sh[4] != 1 or sh[2] == Data.COLORLESS)) else -1
			if k < 0:
				continue
			if big:
				# +1 maximum and +1 mana, like a crystal, without counting as one (the usual
				# crystals keep their schedule).
				p["max_mana"][k] = mini(p["max_mana"][k] + 1, line_cap(p))
				p["mana"][k] = mini(p["mana"][k] + 1, line_cap(p))
				_fx(sh[0], sh[1], FX_ORB, -1)
				shards.remove_at(j)
				_enable(i)  # Enabling: every large crystal picked up.
				break
			# A shard (from a death or an elf) is a third of a mana, added to that line's refill (it
			# can finish a pip).
			p["mana_t"][k] += trickle_frames(p, k) / Data.SHARD_PARTS
			if p["mana_t"][k] >= trickle_frames(p, k):
				p["mana_t"][k] -= trickle_frames(p, k)
				p["mana"][k] += 1
			_fx(sh[0], sh[1], FX_MANA, p["lines"][k])
			shards.remove_at(j)
			break


## p's mana line furthest below its maximum (the first of equals), or -1 if they're all full.
static func emptiest_line(p: Dictionary, skip := -1) -> int:
	var best := -1
	var gap := 0
	for k in p["mana"].size():
		if k == skip:
			continue
		var g: int = p["max_mana"][k] - p["mana"][k]
		if g > gap:
			gap = g
			best = k
	return best


## Where wizard i's n-th crystal appears: somewhere on their half (the same for both machines).
## After the first, it goes in the other half of their side from where they stand: standing in the
## front half (nearer the enemy), it's in the back half, and standing back it's in the front half.
func _crystal_spot(i: int, n: int) -> Array:
	if n == 0:
		var fx: int = Data.FIRST_CRYSTAL[0]
		return [(fx if i == 0 else Data.ARENA_W - fx) * ONE, Data.FIRST_CRYSTAL[1] * ONE]
	var h := FMath.hash2(n * 7 + s["frame"] / 64, 4242 + i)
	var m := Data.CRYSTAL_MARGIN
	var half := Data.ARENA_W / 2
	var px: int = s["players"][i]["x"] / ONE if s["players"].size() > i else 0
	var depth: int = px if i == 0 else Data.ARENA_W - px  # How far from their back wall.
	var x: int
	if depth >= half / 2:
		x = m + h % maxi(half / 2 - m, 1)  # Standing forward: the back half.
	else:
		x = half / 2 + h % maxi(half / 2 - m, 1)  # Standing back: the front half.
	var y := m + (h >> 11) % (Data.ARENA_H - 2 * m)
	if i == 1:
		x = Data.ARENA_W - x
	return [x * ONE, y * ONE]


# --- Bodies ---

func _clamp_pos(b: Dictionary, r_px: int) -> void:
	b["x"] = clampi(b["x"], r_px * ONE, (Data.ARENA_W - r_px) * ONE)
	b["y"] = clampi(b["y"], r_px * ONE, (Data.ARENA_H - r_px) * ONE)


## Pushes overlapping bodies apart. Flyers only bump into flyers.
func _separate() -> void:
	var bodies := []  # [dict, radius, layer]
	for p in s["players"]:
		if p["st"] != ST_DEAD:
			bodies.append([p, Data.WIZ_R * ONE, 0])
	for c in s["cr"]:
		if _alive(c):
			bodies.append([c, _radius(c), 1 if _flies(c) else 0])
	for a in bodies.size():
		for b in range(a + 1, bodies.size()):
			if bodies[a][2] != bodies[b][2]:
				continue
			var da: Dictionary = bodies[a][0]
			var db: Dictionary = bodies[b][0]
			var r: int = (bodies[a][1] + bodies[b][1]) * 3 / 4
			var d2 := FMath.dist2(da["x"], da["y"], db["x"], db["y"])
			if d2 >= r * r:
				continue
			var d := FMath.isqrt(d2)
			var u := FMath.unit(db["x"] - da["x"], db["y"] - da["y"]) if d > 0 else [TRIG, 0]
			var push := (r - d) / 2 + 1
			# Eggs and walls stay put: whatever bumps into them goes round (both ways if both are).
			var fa := _anchored(da)
			var fb := _anchored(db)
			if fa and not fb:
				db["x"] += u[0] * push * 2 / TRIG
				db["y"] += u[1] * push * 2 / TRIG
				continue
			if fb and not fa:
				da["x"] -= u[0] * push * 2 / TRIG
				da["y"] -= u[1] * push * 2 / TRIG
				continue
			da["x"] -= u[0] * push / TRIG
			da["y"] -= u[1] * push / TRIG
			db["x"] += u[0] * push / TRIG
			db["y"] += u[1] * push / TRIG


## An Egg or a Wall (until Winter's Wake): nothing shoves it out of its place.
func _anchored(d: Dictionary) -> bool:
	if not d.has("card"):
		return false
	return d.has("egg_of") or (Data.CARDS[d["card"]].get("wall", false) and not d.get("wall_free", false))


func _fx(x: int, y: int, kind: int, color: int) -> void:
	s["fx"].append([x / ONE, y / ONE, s["frame"], kind, color])
