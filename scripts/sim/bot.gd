class_name Bot
## CPU wizard. input() is a pure function of the Sim state (no memory of its own), so it is
## rollback-safe and gives the same answer on every machine. Buttons it taps are only pressed on
## some frames, so they register as fresh presses.
##
## Select screen: picks a colour mix (it changes from match to match), then readies up.
## Duel: stays on its own half of the court, fetches its mana crystals, casts through the spell
## menu like a player (category, then card, Y to back out), fights creatures that come for it,
## blocks melee and dodges bolts.

const PRESETS := [
	(1 << Data.RED) | (1 << Data.GREEN),
	(1 << Data.WHITE) | (1 << Data.BLUE),
	(1 << Data.BLACK) | (1 << Data.RED) | (1 << Data.GREEN),
	(1 << Data.WHITE) | (1 << Data.BLUE) | (1 << Data.BLACK),
	(1 << Data.WHITE) | (1 << Data.RED) | (1 << Data.GREEN),
	(1 << Data.BLUE) | (1 << Data.BLACK),
	(1 << Data.WHITE) | (1 << Data.GREEN) | (1 << Data.BLUE),
	(1 << Data.BLACK) | (1 << Data.RED),
	1 << Data.WHITE, 1 << Data.BLUE, 1 << Data.BLACK, 1 << Data.RED, 1 << Data.GREEN,
]
## How far back from the net it likes to stand (px), cautious and aggressive.
const BACK_FROM_NET := [280, 110]

## Difficulty (the user's, 2026-12-04): s["bot_level"][i], set by the game from the title menu
## (GameConfig.cpu_level); missing = HARD, the full bot (the tests and screenshot duels). Lower levels
## react to fewer shots and swings, think about casting less often, swing slower, sometimes leave a
## crystal lying, and plan worse (Medium now and then takes its second-best card; Easy casts whatever
## it likes the look of, without saving mana up or the pump plan). Chances come from a hash of the
## frame (a window of frames at a time), so input() stays pure.
const LEVEL_NAMES := ["Easy", "Medium", "Hard"]
const EASY := 0
const MEDIUM := 1
const HARD := 2
const DODGE_PCT := [20, 50, 100]  # Dodges a shot coming at it.
const BLOCK_PCT := [30, 55, 100]  # Blocks a swing (wizard or creature).
const CAST_EVERY := [28, 18, 4]  # Frames between looks at its spell book.
const HIT_EVERY := [26, 15, 9]  # Frames between swings at a creature in its face.
const PUNCH_EVERY := [30, 18, 10]  # ... and at the enemy wizard.
const CRYSTAL_PCT := [45, 70, 100]  # Goes for its large crystal (per 1.5 s).
const SECOND_BEST_PCT := [0, 40, 0]  # Medium: takes its second-best card instead.


## Player i's difficulty.
static func level(s: Dictionary, i: int) -> int:
	var lv: Array = s.get("bot_level", [HARD, HARD])
	return clampi(int(lv[i]), EASY, HARD)


## A yes / no that holds for `window` frames at a time, true pct% of the time (pure: from the frame).
static func _chance(s: Dictionary, i: int, salt: int, window: int, pct: int) -> bool:
	return pct >= 100 or FMath.hash2(int(s["frame"]) / window, salt * 31 + i) % 100 < pct


## A Duelyst "the next one you cast" spell (Flash Reincarnation, Shadow Waltz...) whose boost the bot
## already has waiting: players can stack them, the bot doesn't.
static func _stacked_next(sim: Sim, me: Dictionary, cd: Dictionary) -> bool:
	for e in cd.get("spell", []):
		if str(e.get("do", "")) == "next" and sim.next_stacks(me, str(e.get("key", ""))) > 0:
			return true
	return false


static func input(sim: Sim, i: int) -> int:
	var s := sim.s
	match s["phase"]:
		Sim.PH_MODE:
			# Only P1 picks the mode; a bot P1 (screenshots) takes the one shown.
			return InputBits.BTN_X if i == 0 and s["phase_t"] > 40 and s["frame"] % 8 == 0 else 0
		Sim.PH_SELECT:
			return _select(s, i)
		Sim.PH_FIGHT:
			return _fight(sim, i)
	return 0


static func _select(s: Dictionary, i: int) -> int:
	var sel: Dictionary = s["sel"][i]
	if sel["ready"] or s["phase_t"] < 50 or s["frame"] % 8 != 0:
		return 0
	if not Data.fixed_book(sel["wiz"]).is_empty():
		if not Data.selectable(sel["wiz"], s["mode"]):
			return InputBits.DOWN  # Not this mode's character: the next one.
		return InputBits.BTN_X  # Its colours come with its spell book.
	var want: int = PRESETS[FMath.hash2(s["duels"] + s["frame"] / 100000, 17 + i) % PRESETS.size()]
	if sel["colors"] == want:
		return InputBits.BTN_X
	# Drop colours we don't want first (there's a limit of three), then add the missing ones.
	var extra: int = sel["colors"] & ~want
	var todo: int = extra if extra != 0 else want & ~sel["colors"]
	if (todo >> sel["cur"]) & 1:
		return InputBits.BTN_A
	return InputBits.RIGHT


static func _fight(sim: Sim, i: int) -> int:
	var s := sim.s
	var me: Dictionary = s["players"][i]
	var foe: Dictionary = s["players"][1 - i]
	if me["st"] in [Sim.ST_DEAD, Sim.ST_STUN, Sim.ST_ATTACK, Sim.ST_DODGE] or me["frozen"] > 0:
		return 0
	# Casting: hands are busy, so only walk (the sim ignores anything else).
	var casting: bool = me["cast"] >= 0
	var f: int = s["frame"]
	var ONE := Sim.ONE
	var mx: int = me["x"] / ONE
	var my: int = me["y"] / ONE
	var fx: int = foe["x"] / ONE
	var fy: int = foe["y"] / ONE
	var foe_d := FMath.isqrt(FMath.dist2(mx, my, fx, fy))
	var net := Data.ARENA_W / 2
	var home := -1 if i == 0 else 1  # Which way is back from the net.
	var lv := level(s, i)

	# Off our half: get back first.
	if not Sim.on_own_side(i, me["x"]):
		return _toward(mx, my, net + home * 120, my)

	# Dodge a bolt or fireball that's about to hit.
	if not casting and me["cd"] <= 0 and f % 2 == 0:
		for sh in s["shots"]:
			if sh["own"] == i or sh["kind"] == Sim.SHOT_PING:
				continue
			var sx: int = sh["x"] / ONE
			var sy: int = sh["y"] / ONE
			var d2 := FMath.dist2(mx, my, sx, sy)
			var coming: bool = (mx - sx) * sh["vx"] + (my - sy) * sh["vy"] > 0
			if coming and d2 < 150 * 150 and _chance(s, i, 11, 40, DODGE_PCT[lv]):
				# Sideways to the shot's path.
				return InputBits.DODGE | (InputBits.UP if FMath.hash2(f / 30, i) % 2 == 0 else InputBits.DOWN)

	# Block a wizard swinging at us.
	if not casting and foe["st"] == Sim.ST_ATTACK and foe_d < 130 and foe["st_t"] < Data.ATTACK_HIT_AT 			and _chance(s, i, 23, 60, BLOCK_PCT[lv]):
		return InputBits.BLOCK

	# Cast something useful: work the menu one button press at a time.
	if not casting and f % CAST_EVERY[lv] == 0:
		var pick := _pick_cast(sim, i, me, foe, foe_d)
		if not pick.is_empty():
			var cat: int = pick[0]
			var slot: int = pick[1]
			if me["menu"] == cat:
				if me["page"] != slot / Data.SLOTS:
					return InputBits.PAGE_R
				return InputBits.SLOT_BUTTONS[slot % Data.SLOTS]
			if me["menu"] == Sim.MENU_TOP:
				return InputBits.BTN_Y if cat == Sim.MENU_WINDS else InputBits.SLOT_BUTTONS[cat]
			return InputBits.BTN_Y

	# A creature in our face: block its swing, else hit it.
	var near := _nearest_enemy_creature(s, i, mx, my)
	if not near.is_empty() and not casting:
		var nd := FMath.isqrt(FMath.dist2(mx, my, near["x"] / ONE, near["y"] / ONE))
		if nd < 95:
			if near["st"] == Sim.CR_ATTACK and near["st_t"] < Data.WINDUP and near["st_t"] > 4 					and _chance(s, i, 29, 60, BLOCK_PCT[lv]):
				return InputBits.BLOCK
			if f % HIT_EVERY[lv] == 0:
				return InputBits.ATTACK
		elif nd < 220 and near["tgt"] < 0:
			# Coming for us: meet it (on our side).
			return _toward_own(i, mx, my, near["x"] / ONE, near["y"] / ONE)
	# Wizard in reach over the net: hit it.
	if not casting and foe_d < Data.ATTACK_REACH + Data.WIZ_R and foe["st"] != Sim.ST_DEAD and f % PUNCH_EVERY[lv] == 0:
		return InputBits.ATTACK

	# Our large mana crystal is the whole economy: go and get it.
	if not me["crystal"].is_empty() and _chance(s, i, 37, 90, CRYSTAL_PCT[lv]):
		return _toward_own(i, mx, my, me["crystal"][0] / ONE, me["crystal"][1] / ONE)
	# Mana shards close by on our half that would give us mana.
	var best := []
	var best_d := 260 * 260
	for sh in s["shards"]:
		var sx: int = sh[0] / ONE
		var sy: int = sh[1] / ONE
		if not Sim.on_own_side(i, sh[0]) or Sim.shard_line(me, sh) < 0:
			continue
		var d := FMath.dist2(mx, my, sx, sy)
		if d < best_d:
			best_d = d
			best = [sx, sy]
	if not best.is_empty():
		return _toward(mx, my, best[0], best[1])

	# The pump plan: stand by our backliner so our buffs (closest creature) land on it.
	var pet := _pump_pet(sim, i, me)
	if lv > EASY and not pet.is_empty() and _has_pump_spell(sim, i, me):
		var px: int = pet["x"] / ONE
		var py: int = pet["y"] / ONE
		if FMath.dist2(mx, my, px, py) > 50 * 50:
			return _toward_own(i, mx, my, px + (40 if i == 0 else -40), py)
	# Hold a spot on our half: up at the net when ahead on life, else further back; drift with
	# the enemy wizard up and down the court.
	var aggressive: int = int(me["life"] > foe["life"] + 4 or sim.total_mana(foe) == 0)
	var gx: int = net + home * BACK_FROM_NET[aggressive]
	var sway := 120 if FMath.hash2(f / 90, 5 + i) % 2 == 0 else -120
	var gy: int = clampi(fy + sway, 90, Data.ARENA_H - 90)
	if absi(gx - mx) < 30 and absi(gy - my) < 30:
		return 0
	return _toward_own(i, mx, my, gx, gy)


## [category, slot] of the best card to cast now (slot counts across pages), or [].
static func _pick_cast(sim: Sim, i: int, me: Dictionary, foe: Dictionary, foe_d: int) -> Array:
	var s := sim.s
	var lv := level(s, i)
	var best := []
	var best_score := 0
	var second := []  # (Medium sometimes takes this one.)
	var second_score := 0
	var options := []  # (Easy picks among these.)
	var theirs := 0
	var their_fly := 0
	var near_theirs := 0
	var near_mine := 0
	var r := Data.PYRO_RADIUS * Sim.ONE
	for c in s["cr"]:
		if c["st"] == Sim.CR_DEAD:
			continue
		var close := FMath.dist2(me["x"], me["y"], c["x"], c["y"]) <= r * r
		if c["own"] == i:
			near_mine += int(close)
		else:
			theirs += 1
			their_fly += int(Data.CARDS[c["card"]]["fly"])
			near_theirs += int(close)
	var saving := _saving_for(sim, i, me) if lv > EASY else []
	for cat in [0, 1, 2, Sim.MENU_WINDS]:
		var count: int = me["winds"].size() if cat == Sim.MENU_WINDS else me["book"][cat].size()
		for k in count:
			if not sim.can_cast(i, cat, k):
				continue
			var cd: Dictionary = Data.CARDS[sim.slot_card(i, cat, k)]
			if _stacked_next(sim, me, cd):
				continue  # A "the next one you cast" boost it already has waiting: don't pile them up.
			var line := Sim.line_of(me, cd["c"])
			var form_id := sim.slot_card(i, cat, k)
			# A multi-spell is worth the form it would come out as (-1: none affordable, keep the card).
			if line >= 0 and Data.cast_form(form_id, me["mana"][line]) >= 0:
				form_id = Data.cast_form(form_id, me["mana"][line])
				cd = Data.CARDS[form_id]
			var doomed := false
			var score: int = 12 + cd["cost"] * 3
			if cd.has("up_cost") and line >= 0 and me["mana"][line] >= cd["up_cost"]:
				score = 12 + cd["up_cost"] * 3  # It would come out empowered.
			if cd["k"] == Data.CREATURE and cd.has("p"):
				# Worth what it would come out as (Tarmogoyf's count, a Giant's 8/8), not only its price.
				var st: Array = sim.summon_stats(i, form_id, true)
				score = maxi(score, 12 + (int(st[0]) + int(st[1])) * 2)
				doomed = int(st[1]) <= 0  # It would die on the spot (Death's Shadow at high life).
				var copies := 0
				for c in s["cr"]:
					if c["own"] == i and c["st"] != Sim.CR_DEAD and c["card"] == cd_id(sim, i, cat, k):
						copies += 1
				score -= 8 * copies  # Spread out: a third Deity of Scars is worth less than something new.
			if cd["k"] == Data.CREATURE and _count_mine(s, i) < 2:
				score += 6  # An empty board wants creatures first.
			var pump := _pump_score(sim, i, me, cd) if lv > EASY else -1
			if pump >= 0:
				score = pump
			elif cd["k"] != Data.CREATURE:
				match cd["fx"]:
					Data.FX_GAIN_LIFE:
						score = 24 if me["life"] <= 12 else 0
					Data.FX_NONE:
						# A placeholder that does nothing (the Winds of Fate pool, for now); a Despair / Hate
						# Grudge (a tax on the enemy's next spell) is worth casting.
						score = 24 if cd.has("next_tax") else 0
					Data.FX_SHIELD:
						score = 40 if me["life"] <= 10 and (theirs > 0 or foe_d < 150) else 0
					Data.FX_HYMN, Data.FX_MANA_SHORT:
						score = 26 if sim.total_mana(foe) >= 4 else 0
					Data.FX_DISENCHANT:
						score = 30
					Data.FX_TRANQUILITY:
						var theirs_e: int = foe["ench"].filter(func(e): return not Data.is_equipment(e[0])).size()
						var mine_e: int = me["ench"].filter(func(e): return not Data.is_equipment(e[0])).size()
						score = 30 if theirs_e > mine_e else 0
					Data.FX_FLAME:
						score = _burn_score(sim, i, me, cd)
					Data.FX_BOLT, Data.FX_FIREBALL, Data.FX_MISSILES:
						score = 18 + cd["v"]
					Data.FX_PYROCLASM:
						score = 30 if near_theirs >= 2 and near_theirs > near_mine else 0
					Data.FX_HURRICANE:
						score = 30 if their_fly > 0 else 0
					Data.FX_FREEZE:
						score = 25 if foe_d < 400 or theirs >= 2 else 0
					Data.FX_INFERNO:
						# Only when it hurts them more than us, and doesn't kill us.
						var mine := _count_mine(s, i)
						if me["life"] <= cd["v"]:
							score = 0
						elif foe["life"] <= cd["v"]:
							score = 60
						else:
							score = 30 if theirs >= mine + 2 else 0
					Data.FX_ESHIELD:
						score = 22 if me["life"] <= 14 and me["aura"] == 0 else 0
					Data.FX_PLAGUE_WINDS:
						var net_pw := 0
						for c in s["cr"]:
							if c["st"] != Sim.CR_DEAD:
								net_pw += 1 if c["own"] != i else -1
						score = 20 + 6 * net_pw if net_pw >= 2 else 0
					Data.FX_LIABILITY:
						score = 20 if theirs > _count_mine(s, i) else 0
					Data.FX_HELLFIRE:
						# Only when it wipes out more of theirs than ours and doesn't nearly kill us.
						var net := 0
						var all_n := 0
						for c in s["cr"]:
							if c["st"] != Sim.CR_DEAD and Data.CARDS[c["card"]]["c"] != Data.BLACK:
								net += 1 if c["own"] != i else -1
								all_n += 1
						score = 20 + 6 * net if net >= 2 and me["life"] > cd["v"] + all_n + 4 else 0
					Data.FX_INFEST:
						# Worth it when it kills more of theirs than ours.
						var kills := 0
						for c in s["cr"]:
							if c["st"] != Sim.CR_DEAD and sim.toughness(c) - c["dmg"] <= cd["v"]:
								kills += 1 if c["own"] != i else -1
						score = 20 + 6 * kills if kills > 0 else 0
					Data.FX_BIORHYTHM:
						# Only when it leaves us well ahead: never with no creatures of our own.
						var mine_n := _count_mine(s, i)
						if mine_n == 0:
							score = 0
						elif theirs == 0:
							score = 60
						else:
							score = 25 if foe["life"] - theirs > me["life"] - mine_n + 4 else 0
					Data.FX_PLACE_CRYSTAL:
						# Only with none of ours already lying there, and room for it to grow.
						var waiting := false
						for sh in s["shards"]:
							if sh.size() > 5 and sh[4] == 2 and sh[5] == i:
								waiting = true
						var room: bool = line >= 0 and me["max_mana"][line] < Sim.line_cap(me)
						score = 24 if room and not waiting else 0
					Data.FX_GAIN_CRYSTAL:
						score = 30
					Data.FX_CRYSTAL_BREAK:
						score = 28
					Data.FX_WIND_CHANGE, Data.FX_WIND_FREEZE:
						score = 0  # No sense of the wind yet.
					Data.FX_THREATEN:
						score = 24
					Data.FX_INSURRECTION:
						score = 10 + 8 * theirs
					Data.FX_GROWTH, Data.FX_RECKLESS:
						score = 20 if theirs > 0 else 0
					Data.FX_DRAIN:
						score = 18 + 2 * cd["v"]
					Data.FX_CRUSADE, Data.FX_FERVOR, Data.FX_UNHOLY, Data.FX_BAD_MOON, Data.FX_VIOLENCE, \
							Data.FX_LEVITATION, Data.FX_REGEN, Data.FX_CROSSROADS:
						# Permanent boosts for our creatures: worth it once a couple are out.
						score = 22 if _count_mine(s, i) >= 2 else 0
					Data.FX_PESTILENCE:
						score = 26 if theirs >= 2 and theirs > near_mine else 0
					Data.FX_WILD_GROWTH, Data.FX_IVORY_TOWER, Data.FX_PROTECTION, Data.FX_CAST_PAIN:
						score = 20
					Data.FX_SPELL:
						score = _spell_score(cd, me, theirs, sim, i)
					Data.FX_RUN_WILD:
						score = 18
					Data.FX_OVERRUN:
						score = 10 + 6 * _count_mine(s, i)
					Data.FX_WEAPON, Data.FX_ARMOR, Data.FX_SHIELD_ITEM:
						# Equip it unless the slot already holds something at least as good.
						score = 22 if sim.item_amount(i, cd["fx"]) < cd["v"] else 0
					_:
						# Removal and Control Magic: worth it on a big creature, not a 1/1.
						score = 4 + 7 * _biggest_threat(sim, i)
			# Don't take down one of our own enchantments to make room for another.
			if cd["k"] == Data.ENCHANTMENT and not Data.is_equipment(sim.slot_card(i, cat, k)) and not Sim.free_podium(me, cd["c"]):
				score = 0
			# Save each colour up (to its maximum, or 5) before spending it, so the big cards get
			# cast too; only something urgent (score 30+) jumps the queue.
			var pl: int = Sim.pay_line(me, cd) if cd["c"] != Data.COLORLESS else line
			if pl < 0:
				pl = line
			if lv == HARD and pl >= 0 and me["mana"][pl] < mini(me["max_mana"][pl], 5) and score < 30:
				score = 0
			if not saving.is_empty() and pl == int(saving[0]) and cd_id(sim, i, cat, k) != int(saving[1]) and score < 40:
				score = 0  # Saving this colour for the Giant, nearly affordable.
			if doomed:
				score = 0  # Don't waste the mana on a creature that dies as it arrives.
			if score > 0:
				options.append([cat, k])
			if score > best_score:
				second = best
				second_score = best_score
				best_score = score
				best = [cat, k]
			elif score > second_score:
				second_score = score
				second = [cat, k]
	if lv == EASY and not options.is_empty():
		# Easy: whatever catches its eye (a new pick every 2 s), not the best.
		return options[FMath.hash2(int(s["frame"]) / 120, 41 + i) % options.size()]
	if not second.is_empty() and _chance(s, i, 43, 120, SECOND_BEST_PCT[lv]):
		return second
	return best


## Engulfing Flame and the like (it just hits the closest enemy): worth a lot when that's a creature
## in our face, more when it kills it or leaves it low enough for a punch or two to finish, so the
## bot burns down what's on it before punching (the user's ask, 2026-11-27). Scores of 30+ jump the
## mana-saving queue.
static func _burn_score(sim: Sim, i: int, me: Dictionary, cd: Dictionary) -> int:
	var v: int = cd["v"]
	var tg: Array = sim.targets(i, me["x"], me["y"], cd.get("aim", Data.T_ENEMY | Data.T_CLOSEST))
	if tg.is_empty():
		return 0
	var t: int = tg[0]
	if t == Sim.TARGET_ENEMY_WIZARD:
		return 60 if sim.s["players"][1 - i]["life"] <= v else 18 + v
	if t < 0:
		return 0
	var c := sim.find_creature(t)
	if c.is_empty():
		return 0
	var left: int = sim.toughness(c) - int(c["dmg"])
	var d := FMath.isqrt(FMath.dist2(me["x"] / Sim.ONE, me["y"] / Sim.ONE, c["x"] / Sim.ONE, c["y"] / Sim.ONE))
	if left <= v:
		return 40  # It dies.
	if d < 240:
		if left - v <= 2 * sim.punch_damage(i):
			return 36  # Then a punch or two finishes it.
		return 31  # In our face: wear it down.
	return 18 + v


## The buffs the pump plan uses (the user's, 2026-11-27): get a cheap backliner (Apprentice
## Craftsman, Llanowar Elves) out early and stack the buffs on it, the role-changers (Run Wild,
## Reckless Charge: attacker) last, so it charges as a monster.
const PUMP_FX := [Data.FX_GUIDED, Data.FX_GROWTH, Data.FX_SPIRITUALIZE, Data.FX_HONOR, Data.FX_PUMP, Data.FX_RECKLESS, Data.FX_RUN_WILD]
const PUMP_LAST := [Data.FX_RECKLESS, Data.FX_RUN_WILD]


## Player i's creature the plan pumps: a backliner of ours still at home (not yet sent charging), or {}.
static func _pump_pet(sim: Sim, i: int, me: Dictionary) -> Dictionary:
	var best := {}
	var best_d := 0
	for c in sim.s["cr"]:
		if c["own"] != i or not sim._alive(c) or Data.role_of(c["card"]) != Data.BACKLINE:
			continue
		if sim.role_of(c) != Data.BACKLINE:
			continue  # Already made an attacker (Run Wild / Reckless Charge): it's on its way.
		var d := FMath.dist2(me["x"], me["y"], c["x"], c["y"])
		if best.is_empty() or d < best_d:
			best = c
			best_d = d
	return best


## True if player i can cast one of the pump buffs now.
static func _has_pump_spell(sim: Sim, i: int, me: Dictionary) -> bool:
	for k in me["book"][Data.SORCERY].size():
		var id := sim.slot_card(i, Data.SORCERY, k)
		if id >= 0 and Data.CARDS[id]["fx"] in PUMP_FX and sim.can_cast(i, Data.SORCERY, k):
			return true
	return false


## The pump plan's worth for buff card cd: -1 if it's not a buff or there's no backliner to pump (score
## it the usual way). Our closest creature must be the backliner (we walk over to it first).
static func _pump_score(sim: Sim, i: int, me: Dictionary, cd: Dictionary) -> int:
	if cd["k"] == Data.CREATURE or not cd["fx"] in PUMP_FX:
		return -1
	var pet := _pump_pet(sim, i, me)
	if pet.is_empty():
		return -1
	var near: Dictionary = sim._nearest_creature(me["x"], me["y"], i, 1 << 40, true)
	if int(near.get("id", -1)) != int(pet["id"]) and cd["fx"] != Data.FX_HONOR:
		return 0  # Not standing by it yet: hold the buff.
	var stacked: int = int(pet.get("tbuff", 0)) + int(pet.get("tpow", 0)) + int(pet.get("ttough", 0)) \
		+ (2 if sim.has_kw(pet, Data.KW_FIRST_STRIKE) else 0) + (2 if sim.has_kw(pet, Data.KW_LIFESTEAL) else 0)
	if cd["fx"] in PUMP_LAST:
		# Send it charging once it's built up (or it's the last buff we have).
		return 34 if stacked >= 4 else 0
	return 36  # Urgent: build it up early (jumps the mana-saving queue).


## The card in book slot (cat, k) of player i (as cast).
static func cd_id(sim: Sim, i: int, cat: int, k: int) -> int:
	return sim.slot_card(i, cat, k)


## [line, card] a Giant in player i's book is worth saving that line for: its price now fits the line's
## maximum but not the mana there yet. [] if none.
static func _saving_for(sim: Sim, i: int, me: Dictionary) -> Array:
	for k in me["book"][Data.CREATURE].size():
		var id := sim.slot_card(i, Data.CREATURE, k)
		if id < 0 or not Data.CARDS[id].get("giant", false):
			continue
		var line := Sim.pay_line(me, Data.CARDS[id])
		if line < 0:
			continue
		var price: int = int(Data.CARDS[id]["cost"]) + sim._cost_mod(i, id)
		if price <= int(me["max_mana"][line]) and me["mana"][line] < price and sim.creatures_toward_cap(i) < sim.max_creatures():
			return [line, id]
	return []


## A Workshop sorcery's worth now, by its effect.
static func _spell_score(cd: Dictionary, me: Dictionary, theirs: int, sim: Sim, i: int) -> int:
	match cd["eff"]:
		"damage", "drain":
			return 18 + cd["v"]
		"heal":
			return 24 if me["life"] <= 12 else 0
		"destroy", "return":
			return 4 + 7 * _biggest_threat(sim, i)
		"freeze":
			return 22 if theirs > 0 else 14
		"pump":
			return 20 if theirs > 0 else 0
		"mana":
			return 8
		"protect":
			return 30 if me["life"] <= 10 else 0
	return 10


## Power of the strongest enemy creature in play (0 if none).
static func _biggest_threat(sim: Sim, i: int) -> int:
	var best := 0
	for c in sim.s["cr"]:
		if c["own"] != i and c["st"] != Sim.CR_DEAD:
			best = maxi(best, sim.power(c))
	return best


static func _count_mine(s: Dictionary, i: int) -> int:
	var n := 0
	for c in s["cr"]:
		n += int(c["own"] == i and c["st"] != Sim.CR_DEAD)
	return n


static func _nearest_enemy_creature(s: Dictionary, i: int, mx: int, my: int) -> Dictionary:
	var best := {}
	var best_d := 1 << 40
	for c in s["cr"]:
		if c["own"] == i or c["st"] == Sim.CR_DEAD or c["st"] == Sim.CR_VANISH:
			continue
		var d := FMath.dist2(mx, my, c["x"] / Sim.ONE, c["y"] / Sim.ONE)
		if d < best_d:
			best_d = d
			best = c
	return best


## Toward (tx, ty), but never past our side of the net.
static func _toward_own(i: int, x: int, y: int, tx: int, ty: int) -> int:
	var net := Data.ARENA_W / 2
	tx = mini(tx, net - 50) if i == 0 else maxi(tx, net + 50)
	return _toward(x, y, tx, ty)


static func _toward(x: int, y: int, tx: int, ty: int) -> int:
	var m := 0
	var dx := tx - x
	var dy := ty - y
	var dead := 10
	# Only press a second axis when it's a real part of the direction.
	if absi(dx) > dead and absi(dx) * 5 > absi(dy) * 2:
		m |= InputBits.RIGHT if dx > 0 else InputBits.LEFT
	if absi(dy) > dead and absi(dy) * 5 > absi(dx) * 2:
		m |= InputBits.DOWN if dy > 0 else InputBits.UP
	return m
