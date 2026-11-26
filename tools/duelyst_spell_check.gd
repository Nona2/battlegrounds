extends SceneTree
## Dev tool: casts every Duelyst spell once in a bot duel and prints what changed (life, creatures,
## damage), then lets two bots play a while. Headless:
##   Godot --headless --path . -s res://tools/duelyst_spell_check.gd


func _initialize() -> void:
	Data.load_cards()
	var spells := []
	for id in Data.CARDS.size():
		if Data.CARDS[id]["fx"] == Data.FX_DUELYST_SPELL:
			spells.append(id)
	print("%d Duelyst spells" % spells.size())
	for id in spells:
		var w := _duel()
		for f in 60 * 12:
			_step(w)
		# Three creatures a side, spread over each half.
		for i in 2:
			var book: Array = w.s["players"][i]["book"][Data.CREATURE]
			for m in 3:
				var x: int = (150 + m * 60) if i == 0 else (Data.ARENA_W - 150 - m * 60)
				w._spawn_creature(book[m], i, x * Sim.ONE, (120 + m * 70) * Sim.ONE, 0 if i == 0 else 128, (120 + m * 70) * Sim.ONE)
		var p: Dictionary = w.s["players"][0]
		var before := _state(w)
		var ok: bool = w._duelyst_spell_ok(0, p, Data.CARDS[id])
		w._resolve(0, p, id)
		print("%-24s ok=%s  %s -> %s" % [Data.CARDS[id]["n"], ok, before, _state(w)])
	# Bots that cast them.
	var w := _duel()
	var cast := 0
	for f in 60 * 90:
		_step(w)
		for fx in w.s["fx"]:
			if fx[3] == Sim.FX_DUELYST and fx[2] == w.s["frame"] - 1:
				cast += 1
	print("bot duel: %d spell animations, lives %d / %d, phase %d" % [cast, w.s["players"][0]["life"], w.s["players"][1]["life"], w.s["phase"]])
	quit()


func _duel() -> Sim:
	var w := Sim.new()
	w.set_mode(Data.MODE_DUELYST)
	for i in 2:
		w.s["sel"][i]["wiz"] = Data.nth_selectable(i * 3, Data.MODE_DUELYST)
		Sim._apply_book(w.s["sel"][i])
		w.s["sel"][i]["ready"] = true
	return w


func _step(w: Sim) -> void:
	w.input_history[w.world_frame] = PackedInt32Array([Bot.input(w, 0), Bot.input(w, 1)])
	w.tick()


func _state(w: Sim) -> String:
	var mine := 0
	var theirs := 0
	var dmg := 0
	var pw := 0
	for c in w.s["cr"]:
		if not Sim._alive(c):
			continue
		if c["own"] == 0:
			mine += 1
			pw += w._power(c)
		else:
			theirs += 1
		dmg += c["dmg"]
	return "life %d/%d cr %d/%d dmg %d pow0 %d" % [w.s["players"][0]["life"], w.s["players"][1]["life"], mine, theirs, dmg, pw]
