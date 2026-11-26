extends SceneTree
## Dev tool: every Duelyst unit with a trigger (start / end of turn, Blood Surge, Bond, on spell,
## Rancour, Rizen, eggs) in a staged duel, firing each event once and printing what changed:
## lives, creature counts (eggs), damage and player 0's total power. Headless:
##   Godot --headless --path . -s res://tools/duelyst_trigger_check.gd

const KEYS := ["start", "end", "surge", "bond", "on_spell", "og", "rancour", "moloki", "dread", "rizen", "on_heal", "on_hurt", "deathwatch", "every_turn", "ally", "on_fight", "zeal_pow"]


func _initialize() -> void:
	Data.load_cards()
	for id in Data.CARDS.size():
		var cd: Dictionary = Data.CARDS[id]
		if not cd.get("duelyst", false) or cd["k"] != Data.CREATURE or cd.get("hidden", false):
			continue
		var keys := KEYS.filter(func(k): return cd.has(k))
		if keys.is_empty() or (keys == ["og"] and not str(cd["og"]).contains("egg") and not str(cd["og"]).contains("hatch")):
			continue
		var w := _duel()
		var p: Dictionary = w.s["players"][0]
		var line := "%-20s %s:" % [cd["n"], ",".join(keys)]
		# A friend of its tribe (for Bond), an egg (for Wild Inceptor), two enemies.
		var tribe: Array = cd.get("types", [])
		var friend := -1
		for j in Data.CARDS.size():
			if Data.CARDS[j].get("duelyst", false) and Data.CARDS[j]["k"] == Data.CREATURE and j != id \
					and not Data.CARDS[j].get("hidden", false) and (tribe.is_empty() or Data.has_type(j, tribe[0])):
				friend = j
				break
		w._spawn_creature(friend, 0, 200 * Sim.ONE, 150 * Sim.ONE, 0, 150 * Sim.ONE)
		w._spawn_egg(friend, 0, 160 * Sim.ONE, 250 * Sim.ONE)
		for m in 2:
			var foe: Array = w.s["players"][1]["book"][Data.CREATURE]
			w._spawn_creature(foe[m], 1, (Data.ARENA_W - 200 - m * 60) * Sim.ONE, (150 + m * 80) * Sim.ONE, 128, 150 * Sim.ONE)
		if cd.has("rizen"):
			# Rizen on the other side; we cast a creature.
			w._spawn_creature(id, 1, (Data.ARENA_W - 300) * Sim.ONE, 300 * Sim.ONE, 128, 300 * Sim.ONE)
			line += " before " + _state(w)
			w._resolve(0, p, friend)
			print(line + " | we cast: " + _state(w))
			continue
		line += " " + _state(w)
		w._resolve(0, p, id)  # Cast: Opening Gambit, Bond.
		var c: Dictionary = w.s["cr"].filter(func(o): return o["card"] == id and o["own"] == 0).back()
		line += " | cast " + _state(w)
		w._resolve(0, p, Data.card_id("True Strike"))
		line += " | sorcery " + _state(w)
		w._resolve(0, p, Data.card_id("Overload"))
		line += " | bloodbound " + _state(w)
		p["inv"] = 0
		w.hurt_wizard(0, 3, p["x"], p["y"], false, true)
		line += " | hit 3 " + _state(w)
		w._vanish(c)
		line += " | vanish " + _state(w)
		for f in Data.VANISH_FRAMES + 2:
			w.input_history[w.world_frame] = PackedInt32Array([0, 0])
			w.tick()
		line += " | respawn " + _state(w)
		print(line)
	quit()


func _duel() -> Sim:
	var w := Sim.new()
	w.set_mode(Data.MODE_DUELYST)
	for i in 2:
		w.s["sel"][i]["wiz"] = Data.nth_selectable(i * 3, Data.MODE_DUELYST)
		Sim._apply_book(w.s["sel"][i])
		w.s["sel"][i]["ready"] = true
	for f in 900:
		w.input_history[w.world_frame] = PackedInt32Array([0, 0])
		w.tick()
	for c in w.s["cr"].duplicate():
		w.s["cr"].erase(c)
	return w


func _state(w: Sim) -> String:
	var n := [0, 0]
	var eggs := 0
	var dmg := 0
	var pw := 0
	for c in w.s["cr"]:
		if not Sim._alive(c):
			continue
		n[c["own"]] += 1
		eggs += int(c.has("egg_of"))
		dmg += c["dmg"]
		if c["own"] == 0:
			pw += w._power(c)
	return "L%d/%d C%d/%d E%d D%d P%d" % [w.s["players"][0]["life"], w.s["players"][1]["life"], n[0], n[1], eggs, dmg, pw]
