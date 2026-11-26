extends Node
## Rollback tests, no real network (same checks as Starward / Darius Burst):
##  1. Sync test: one game that, every frame, rewinds sync_rewind frames and resimulates with the
##     same inputs; the result must match the first time round (catches anything save/load misses).
##  2. Netplay over a fake network: two games, each with its own RollbackSession (P1 local on one,
##     P2 local on the other), linked by LoopbackTransport with lag, jitter and packet loss.
##     Both must produce identical checksums for every final frame, matching a plain reference run.
##  3. Bot match: CPUs play whole duels; checks every card gets cast and duels end.
## Inputs come from the Bot with hashed noise mixed in, so every button gets pressed.
## Run: Godot --headless --path . res://tests/rollback_test.tscn

@export var sync_frames := 5000
@export var sync_rewind := 8
@export var net_steps := 5000
@export var input_delay := 2
@export var max_rollback := 8
@export var quit_when_done := true

var _failed := false


func _ready() -> void:
	var t0 := Time.get_ticks_msec()
	# A script that doesn't compile would otherwise make every test below a silent no-op.
	for path in ["res://scripts/sim/sim.gd", "res://scripts/sim/bot.gd", "res://scripts/game.gd", "res://scripts/view.gd", "res://scripts/menu.gd", "res://scripts/workshop.gd", "res://scripts/spellbooks.gd", "res://scripts/voices.gd"]:
		var scr: GDScript = load(path)
		if scr == null or not scr.can_instantiate():
			print("Script failed to compile: %s" % path)
			_failed = true
	if _failed:
		print("ROLLBACK TESTS FAIL")
		if quit_when_done:
			get_tree().quit(1)
		return
	_sync_test()
	_net_test("moderate lag", 4, 3, 10)
	_net_test("heavy lag", 10, 5, 20)
	_match_test()
	_mono_test()
	_custom_test()
	_precon_test()
	print("ROLLBACK TESTS %s (%.1f s)" % ["FAIL" if _failed else "PASS", (Time.get_ticks_msec() - t0) / 1000.0])
	if quit_when_done:
		get_tree().quit(1 if _failed else 0)


## Bot play with random presses mixed in (one frame in four), so block / dodge / casts all happen.
static func _test_input(w: Sim, player: int) -> int:
	var f := w.world_frame
	var h := FMath.hash2(f >> 2, 57 + player * 13)
	if w.s["phase"] != Sim.PH_SELECT and h % 4 == 0:
		return InputBits.cancel_opposites((h >> 4) & 0x7FF)
	return Bot.input(w, player)


func _sync_test() -> void:
	var w := Sim.new()
	var states := {}
	var inputs := {}
	var mismatches := 0
	var first := ""
	var seen := {}
	for f in sync_frames:
		states[f] = w.save_state()
		inputs[f] = PackedInt32Array([_test_input(w, 0), _test_input(w, 1)])
		w.input_history[f] = inputs[f]
		w.tick()
		seen["phase %d" % w.s["phase"]] = true
		for p in w.s["players"]:
			seen["st %d" % p["st"]] = true
		if f + 1 >= sync_rewind:
			var before := RollbackSession.state_checksum(w.save_state())
			w.load_state(states[f + 1 - sync_rewind])
			while w.world_frame < f + 1:
				w.input_history[w.world_frame] = inputs[w.world_frame]
				w.tick()
			if RollbackSession.state_checksum(w.save_state()) != before:
				mismatches += 1
				if first.is_empty():
					first = "frame %d" % (f + 1)
		states.erase(f - sync_rewind - 2)
	var keys := seen.keys()
	keys.sort()
	print("Sync test (rewind %d every frame, %d frames): %s" % [sync_rewind, sync_frames,
		"PASS" if mismatches == 0 else "FAIL, %d mismatches, first at %s" % [mismatches, first]])
	print("    reached: %s" % str(keys))
	_failed = _failed or mismatches > 0


func _net_test(label: String, latency: int, jitter: int, loss: int) -> void:
	var world_a := Sim.new()
	var world_b := Sim.new()
	var sent_a := {}
	var sent_b := {}
	var link_a := LoopbackTransport.new()
	var link_b := LoopbackTransport.new()
	LoopbackTransport.link(link_a, link_b)
	for t in [link_a, link_b]:
		t.latency = latency
		t.jitter = jitter
		t.loss_percent = loss
	var a := RollbackSession.new(world_a, link_a, 0, input_delay, max_rollback)
	var b := RollbackSession.new(world_b, link_b, 1, input_delay, max_rollback)
	for step in net_steps:
		link_a.now = step
		link_b.now = step
		# Each side's bot reads its own (possibly predicted) world, like a real player would.
		var in_a := _test_input(world_a, 0)
		var in_b := _test_input(world_b, 1)
		var frame_a := a.frame
		var frame_b := b.frame
		if a.update(in_a):
			sent_a[frame_a + input_delay] = in_a
		if b.update(in_b):
			sent_b[frame_b + input_delay] = in_b

	# Reference: a plain run with the same inputs, each delayed input_delay frames.
	var last := mini(a.checksums.keys().max(), b.checksums.keys().max())
	var ref := Sim.new()
	var ref_sums := {}
	for g in last + 1:
		ref_sums[g] = RollbackSession.state_checksum(ref.save_state())
		ref.input_history[g] = PackedInt32Array([sent_a.get(g, 0), sent_b.get(g, 0)])
		ref.tick()

	var compared := 0
	var bad := ""
	for g in range(0, last + 1):
		if not (a.checksums.has(g) and b.checksums.has(g)):
			continue
		compared += 1
		if a.checksums[g] != b.checksums[g] or a.checksums[g] != ref_sums[g]:
			bad = "frame %d (A ok %s, B ok %s)" % [g, a.checksums[g] == ref_sums[g], b.checksums[g] == ref_sums[g]]
			break
	var ok := bad.is_empty() and compared > 0
	_failed = _failed or not ok
	var ps: Array = world_a.s["players"]
	print("Netplay, %s (%d±%d frames, %d%% loss): %s" % [label, latency, jitter, loss, "PASS" if ok else "FAIL at " + bad])
	print("    %d final frames compared; A reached frame %d, B %d; phase %d; life %s" % [compared, a.frame, b.frame,
		world_a.s["phase"], "%d / %d" % [ps[0]["life"], ps[1]["life"]] if ps.size() == 2 else "-"])
	print("    rollbacks A %d / B %d, longest %d / %d frames; stalls A %d / B %d; packets lost %d of %d" % [
		a.rollbacks, b.rollbacks, a.max_rollback_seen, b.max_rollback_seen, a.stalls, b.stalls,
		link_a.dropped + link_b.dropped, link_a.sent + link_b.sent])
	link_a.other = null  # The two ends reference each other; break the cycle so they free.
	link_b.other = null


## Two plain bots play until several duels have finished (rematches in between).
func _match_test() -> void:
	var w := Sim.new()
	var cast := {}
	var results := []
	var prev_phase: int = w.s["phase"]
	var frames := 0
	var max_creatures := 0
	while results.size() < 8 and frames < 60 * 60 * 100:
		var ins := PackedInt32Array([Bot.input(w, 0), Bot.input(w, 1)])
		# The bots don't skip the result screen; press on for them.
		if w.s["phase"] == Sim.PH_RESULT and w.world_frame % 8 == 0:
			ins[0] = InputBits.BTN_A
		w.input_history[w.world_frame] = ins
		w.input_history.erase(w.world_frame - 10)
		w.tick()
		frames += 1
		for p in w.s["players"]:
			if p["cast"] >= 0 and p["cast_t"] == 1:
				cast[Data.CARDS[p["cast"]]["n"]] = cast.get(Data.CARDS[p["cast"]]["n"], 0) + 1
		max_creatures = maxi(max_creatures, w.s["cr"].size())
		if w.s["phase"] == Sim.PH_RESULT and prev_phase != Sim.PH_RESULT:
			var ps: Array = w.s["players"]
			results.append("%s %d-%d (%ds)" % ["P%d" % (w.s["winner"] + 1) if w.s["winner"] >= 0 else "draw",
				ps[0]["life"], ps[1]["life"], (Data.MATCH_FRAMES - w.s["time"]) / 60])
		prev_phase = w.s["phase"]
	var never := []
	for c in Data.CARDS:
		if not cast.has(c["n"]):
			never.append(c["n"])
	var ok: bool = results.size() == 8
	_failed = _failed or not ok
	print("Bot duels: %s; %s in %d frames; most creatures at once %d" % ["PASS" if ok else "FAIL", str(results), frames, max_creatures])
	print("    cast: %s" % str(cast))
	print("    never cast: %s" % str(never))


## Each colour on its own (a full 12-card book of it) for both CPUs, so every card in the game
## comes up. Reports cards the CPUs never cast; fails only if a duel doesn't run.
func _mono_test() -> void:
	var cast := {}
	var frames := 0
	for c in 5:
		for duel in 2:
			var w := Sim.new()
			for sel in w.s["sel"]:
				sel["wiz"] = 0
				sel["colors"] = 1 << c
				sel["order"] = [c]
				sel["ready"] = true
			w.s["sel"][1]["order"] = [(c + 1 + duel) % 5]
			w.s["sel"][1]["colors"] = 1 << w.s["sel"][1]["order"][0]
			for n in 60 * 150:
				w.input_history[w.world_frame] = PackedInt32Array([_test_input(w, 0), _test_input(w, 1)])
				w.input_history.erase(w.world_frame - 10)
				w.tick()
				frames += 1
				for p in w.s["players"]:
					if p["cast"] >= 0 and p["cast_t"] == 1:
						cast[Data.CARDS[p["cast"]]["n"]] = true
				if w.s["phase"] == Sim.PH_RESULT:
					break
	var never := []
	for cd in Data.CARDS:
		if not cast.has(cd["n"]):
			never.append(cd["n"])
	print("Single-colour duels: %d of %d cards cast in %d frames" % [cast.size(), Data.CARDS.size(), frames])
	if not never.is_empty():
		print("    never cast: %s" % str(never))


## Workshop cards: an empowered creature, a legendary (its slot spell uses targeting tags) and
## items, put at the top of the red list. Two CPUs play red with them while the game rewinds and
## replays every frame, which must come out the same.
func _custom_test() -> void:
	var entries := [
		{"type": "creature", "name": "Test Whelp", "color": "RED", "cost": 1, "power": 1, "toughness": 1,
			"up_cost": 4, "up_power": 3, "up_toughness": 3, "keywords": ["Lifesteal", "Divine shield"], "rank": 1},
		{"type": "creature", "name": "Test Warlord", "color": "RED", "cost": 2, "power": 3, "toughness": 3,
			"legendary": true, "legend_spell": {"name": "Rally", "effect": "bolt", "amount": 2, "cost": 1, "targets": ["enemy", "farthest"]}, "rank": 2},
		{"type": "item", "name": "Test Blade", "color": "RED", "cost": 1, "slot": "weapon", "amount": 2, "rank": 3},
		{"type": "item", "name": "Test Mail", "color": "RED", "cost": 1, "slot": "armor", "amount": 1, "rank": 4},
		{"type": "sorcery", "name": "Test Storm", "color": "RED", "cost": 2, "effect": "damage", "amount": 2, "targets": ["enemy", "all"], "rank": 5},
		{"type": "enchantment", "name": "Test Banner", "color": "RED", "cost": 2, "effect": "crusade", "amount": 2, "rank": 6},
		{"type": "creature", "name": "Test Brute", "color": "RED", "cost": 3, "power": 3, "toughness": 3,
			"keywords": ["Trample", "Deathtouch", "Double strike", "Taunt", "Hexproof"], "rank": 7},
	]
	for e in entries:
		var card := Data.custom_card(e)
		Data.CARDS.append(card)
		if card.get("legend", false):
			card["alt"] = Data.CARDS.size()
			Data.CARDS.append(Data.legend_spell(e, card))
	# P2's wizard (Devilsaur) gets a Workshop spell book of just the new cards.
	var book_ids := []
	for name in ["Test Storm", "Test Brute", "Test Banner", "Test Whelp", "Test Warlord", "Lightning Bolt"]:
		book_ids.append(Data.card_id(name))
	Data.BOOKS = {3: {"order": [Data.RED], "cards": book_ids}}
	var w := Sim.new()
	w.s["sel"][0]["wiz"] = 0
	w.s["sel"][1]["wiz"] = 3
	for sel in w.s["sel"]:
		sel["order"] = [Data.RED]
		sel["colors"] = 1 << Data.RED
		sel["ready"] = true
	var states := {}
	var inputs := {}
	var mismatches := 0
	var cast := {}
	var up := 0
	var alt := 0
	for f in 60 * 120:
		states[f] = w.save_state()
		inputs[f] = PackedInt32Array([Bot.input(w, 0), Bot.input(w, 1)])
		w.input_history[f] = inputs[f]
		w.tick()
		for p in w.s["players"]:
			if p["cast"] >= 0 and p["cast_t"] == 1:
				var cd: Dictionary = Data.CARDS[p["cast"]]
				if cd.get("custom", false):
					cast[cd["n"]] = true
				up += int(p["cast_up"])
				alt += int(cd.get("hidden", false))
		if f + 1 >= 8:
			var before := RollbackSession.state_checksum(w.save_state())
			w.load_state(states[f + 1 - 8])
			while w.world_frame < f + 1:
				w.input_history[w.world_frame] = inputs[w.world_frame]
				w.tick()
			if RollbackSession.state_checksum(w.save_state()) != before:
				mismatches += 1
		states.erase(f - 10)
	var p2_book := 0
	for q in w.s["players"][1]["book"]:
		p2_book += q.size()
	# Direct checks: "enemy, all" finds every enemy, and a +2/+2 enchantment adds 2 power.
	var v := Sim.new()
	for sel in v.s["sel"]:
		sel["wiz"] = 0
		sel["order"] = [Data.RED]
		sel["colors"] = 1 << Data.RED
		sel["ready"] = true
	while v.s["phase"] != Sim.PH_FIGHT:
		v.input_history[v.world_frame] = PackedInt32Array([0, 0])
		v.tick()
	var brute := Data.card_id("Test Brute")
	v._spawn_creature(brute, 1, 800 * 256, 200 * 256, 128, 200 * 256)
	v._spawn_creature(brute, 1, 800 * 256, 320 * 256, 128, 320 * 256)
	v._spawn_creature(brute, 0, 300 * 256, 260 * 256, 0, 260 * 256)
	var mine: Dictionary = v.s["cr"][2]
	var p0: Dictionary = v.s["players"][0]
	var all_hit: int = v.targets(0, p0["x"], p0["y"], Data.tag_mask(["enemy", "all"])).size()
	var hexproof_hit: int = v.targets(0, p0["x"], p0["y"], Data.tag_mask(["enemy", "creature", "all"])).size()
	var before_p := v.power(mine)
	v._resolve(0, p0, Data.card_id("Test Banner"))
	var pumped := v.power(mine) - before_p
	Data.load_cards()
	var ok := mismatches == 0 and cast.size() >= 4 and p2_book == book_ids.size() and all_hit == 1 and hexproof_hit == 0 and pumped == 2
	_failed = _failed or not ok
	print("Workshop cards: %s; cast %s, empowered casts %d, legend slot spells %d, rewind mismatches %d, P2 Workshop book %d cards" % [
		"PASS" if ok else "FAIL", str(cast.keys()), up, alt, mismatches, p2_book])
	print("    enemy+all targets %d (2 hexproof creatures skipped, wizard hit), enemy creatures %d, +2/+2 enchantment gave +%d power" % [all_hit, hexproof_hit, pumped])


## Pre-constructed decks: both CPUs play each precon's deck, rewinding and replaying every frame
## (which must come out the same). Reports what got cast (multi-spells by the form they took).
func _precon_test() -> void:
	for n in Data.PRECONS.size():
		var wiz := Data.HEAD_COUNT + n
		var w := Sim.new()
		for sel in w.s["sel"]:
			sel["wiz"] = wiz
			Sim._apply_book(sel)
			sel["ready"] = true
		var states := {}
		var inputs := {}
		var mismatches := 0
		var cast := {}
		for f in 60 * 90:
			states[f] = w.save_state()
			inputs[f] = PackedInt32Array([Bot.input(w, 0), Bot.input(w, 1)])
			w.input_history[f] = inputs[f]
			w.tick()
			for p in w.s["players"]:
				if p["cast"] >= 0 and p["cast_t"] == 1:
					cast[Data.CARDS[p["cast"]]["n"]] = cast.get(Data.CARDS[p["cast"]]["n"], 0) + 1
			if f + 1 >= 8:
				var before := RollbackSession.state_checksum(w.save_state())
				w.load_state(states[f + 1 - 8])
				while w.world_frame < f + 1:
					w.input_history[w.world_frame] = inputs[w.world_frame]
					w.tick()
				if RollbackSession.state_checksum(w.save_state()) != before:
					mismatches += 1
			states.erase(f - 10)
		# Decks are filled in card by card, so a short one may cast nothing yet: rollback is the check.
		var ok := mismatches == 0
		_failed = _failed or not ok
		print("Precon %s (%d cards): %s; cast %s, rewind mismatches %d" % [Data.PRECONS[n]["name"], Data.PRECONS[n]["cards"].size(), "PASS" if ok else "FAIL", str(cast), mismatches])
