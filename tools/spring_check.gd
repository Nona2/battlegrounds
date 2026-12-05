extends SceneTree
## Dev tool: Plus South+ Avatar of Spring / Spring Caller loop, High King of Grudges, Tarmogoyf's
## count. Headless: Godot --headless --path . -s res://tools/spring_check.gd


func _initialize() -> void:
	Data.load_cards()
	var w := Sim.new()
	w.set_mode(Data.MODE_SOUTH_PLUS)
	for i in 2:
		w.s["sel"][i]["wiz"] = Data.nth_selectable(i, Data.MODE_SOUTH_PLUS)
		Sim._apply_book(w.s["sel"][i])
		w.s["sel"][i]["ready"] = true
	for f in 900:
		w.input_history[w.world_frame] = PackedInt32Array([0, 0])
		w.tick()
	for c in w.s["cr"].duplicate():
		w.s["cr"].erase(c)
	var p: Dictionary = w.s["players"][0]
	var av := -1
	for k in Data.CARDS.size():
		if Data.CARDS[k].get("spring_avatar", false):
			av = k
	var sc := Data.card_id_any("Spring Caller")
	print("Avatar id %d in South+: %s, cost %s, payable tri: %s" % [av, Data.in_mode(av, Data.MODE_SOUTH_PLUS), Data.cost_text(av), Data.payable(av, 3)])
	p["book"][Data.CREATURE][0] = av
	# Graveyards: a sorcery, a Goblin, an Elf, an enchantment.
	for n in ["Lightning Bolt", "Goblin Balloon Brigade", "Llanowar Elves", "Bad Moon"]:
		var id := Data.card_id_any(n)
		if id >= 0:
			w.s["players"][1]["graveyard"].append(id)
	print("goyf_types %d, goyf_kinds %d, goyf_meter(0) %d" % [w.goyf_types(), w.goyf_kinds(), w.goyf_meter(0)])
	print("preview Avatar: ", w.summon_stats(0, av, true))
	var shots0: int = w.s["shots"].size()
	w._resolve(0, p, av)
	var c: Dictionary = w.s["cr"].back()
	print("Avatar out: %d/%d ctr %d, bolts %d" % [w._power(c), w._toughness(c), int(c.get("ctr", 0)), w.s["shots"].size() - shots0])
	print("while out: blocked %s" % (w._legend_anywhere(av) or w.legend_spent(0, av)))
	w._kill_creature(c, -1, false)
	print("slot after its death: ", Data.CARDS[w.slot_card(0, Data.CREATURE, 0)]["n"])
	w._resolve(0, p, sc)
	var c2: Dictionary = w.s["cr"].back()
	print("Spring Caller: %d/%d role %d reach %s" % [w._power(c2), w._toughness(c2), w.role_of(c2), w.has_kw(c2, Data.KW_REACH)])
	w._kill_creature(c2, -1, false)
	print("slot after Caller's death: ", Data.CARDS[w.slot_card(0, Data.CREATURE, 0)]["n"], ", goyf_types now %d" % w.goyf_types())
	print("after the loop: blocked %s" % (w._legend_anywhere(av) or w.legend_spent(0, av)))
	# High King of Grudges.
	var gk := Data.card_id_any("High King of Grudges")
	shots0 = w.s["shots"].size()
	w._resolve(0, p, gk)
	var g: Dictionary = w.s["cr"].back()
	print("HKoG: %d/%d role %d reach %s provoke %s bolts %d" % [w._power(g), w._toughness(g), w.role_of(g), w.has_kw(g, Data.KW_REACH), w.has_kw(g, Data.KW_PROVOKE), w.s["shots"].size() - shots0])
	quit()
