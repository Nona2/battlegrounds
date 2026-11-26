extends SceneTree
## Dev tool: equips each Duelyst artifact in a bot duel and checks what it does (punch damage,
## durability, effects). Headless:
##   Godot --headless --path . -s res://tools/duelyst_artifact_check.gd


func _initialize() -> void:
	Data.load_cards()
	for id in Data.CARDS.size():
		if Data.CARDS[id]["fx"] != Data.FX_ARTIFACT:
			continue
		var w := Sim.new()
		w.set_mode(Data.MODE_DUELYST)
		for i in 2:
			w.s["sel"][i]["wiz"] = Data.nth_selectable(i * 3, Data.MODE_DUELYST)
			Sim._apply_book(w.s["sel"][i])
			w.s["sel"][i]["ready"] = true
		for f in 60 * 5:
			w.input_history[w.world_frame] = PackedInt32Array([0, 0])
			w.tick()
		var p: Dictionary = w.s["players"][0]
		w._resolve(0, p, id)
		var o: Dictionary = w.s["players"][1]
		# Spawn an enemy creature next to us and punch it, then take three hits.
		var book: Array = o["book"][Data.CREATURE]
		w._spawn_creature(book[0], 1, p["x"] + 20 * Sim.ONE, p["y"], 128, p["y"])
		var c: Dictionary = w.s["cr"].back()
		c["frozen"] = 600
		for f in 90:
			w.input_history[w.world_frame] = PackedInt32Array([0, 0])
			w.tick()
		c["x"] = p["x"] + 20 * Sim.ONE
		c["y"] = p["y"]
		c["frozen"] = 0
		c["t"] = 50
		var p0 := w._power(c)
		p["face"] = 0
		var crs: int = w.s["cr"].size()
		w._melee(0, p)
		var punched: int = c["dmg"]
		w._resolve(0, p, Data.card_id("True Strike"))
		var after := "ench %d, punch %d, then True Strike->%d dmg, frozen %d, its power %d->%d, cr +%d, enemy life %d" % [p["ench"].size(), punched, c["dmg"], c["frozen"], p0, w._power(c), w.s["cr"].size() - crs, o["life"]]
		p["life"] = 2
		for k in 3:
			p["inv"] = 0
			p["st"] = Sim.ST_IDLE
			w.hurt_wizard(0, 5, o["x"], o["y"], false, true)
		var left: int = p["ench"].filter(func(e): return e[0] == id).size()
		print("%-22s %s | after 3 hits: life %d, still on %s" % [Data.CARDS[id]["n"], after, p["life"], left])
	quit()
