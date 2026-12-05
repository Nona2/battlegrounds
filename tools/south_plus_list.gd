extends SceneTree
## Dev tool: writes data/south_plus_cards.json, every card Plus South+ plays (what Spell Books offers
## there, plus the cards those turn into: multi-spell forms, the Book of Tranquility's High Kings and
## placeholder, High King of Grudges and its Memories). tools/export_spells.py runs it for the
## spreadsheet's "South+" tab. Headless:
##   Godot --headless --path . -s res://tools/south_plus_list.gd

const OUT := "res://data/south_plus_cards.json"


func _initialize() -> void:
	Data.load_cards()
	var out := []
	var seen := {}
	for c in Data.mode_colors(Data.MODE_SOUTH_PLUS) + [Data.COLORLESS]:
		for id in Data.mode_cards_of_color(c, Data.MODE_SOUTH_PLUS):
			_add(out, seen, id, "In spell books")
			var cd: Dictionary = Data.CARDS[id]
			for f in cd.get("forms", []):
				_add(out, seen, f, "Form of " + str(cd["n"]))
			if cd.has("low_form"):
				_add(out, seen, Data.card_id_any(str(cd["low_form"])), "Form of " + str(cd["n"]))
			if cd.has("alt"):
				_add(out, seen, int(cd["alt"]), "Its slot while " + str(cd["n"]) + " is out")
			if cd.has("breaks_id"):
				_add(out, seen, int(cd["breaks_id"]), "Its slot once " + str(cd["n"]) + " breaks")
			for n in cd.get("breaks_book", []):
				_add(out, seen, Data.card_id_any(str(n)), "Joins the enchantment page when " + str(cd["n"]) + " breaks")
	var hk := Data.card_id_any("High King of Grudges")
	if hk >= 0:
		_add(out, seen, hk, "Joins the enchantment page once all three High Kings have died")
		for n in Data.CARDS[hk].get("shards", []):
			_add(out, seen, Data.card_id_any(str(n)), "Its slot after High King of Grudges dies")
	for n in Data.SOUTH_PLUS_ASIDE:
		_add(out, seen, Data.card_id_any(str(n)), "Set aside")  # (The "South+ set aside" tab.)
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	f.store_string(JSON.stringify(out, "\t"))
	f.close()
	print("Wrote %s (%d cards)." % [OUT, out.size()])
	quit()


func _add(out: Array, seen: Dictionary, id: int, source: String) -> void:
	if id < 0 or seen.has(id):
		return
	seen[id] = true
	var cd: Dictionary = Data.CARDS[id]
	var e := {
		"name": cd["n"], "color": Data.COLOR_NAMES[cd["c"]], "kind": ["Sorcery", "Creature", "Enchantment"][cd["k"]],
		"cost": cd["cost"], "text": cd["txt"], "source": source,
		"types": ", ".join(cd.get("types", [])),
	}
	if cd["k"] == Data.CREATURE:
		e["power"] = cd["p"]
		e["tough"] = cd["t"]
	e["artifact"] = Data.is_artifact(id) or Data.is_equipment(id)
	if cd.has("hybrid"):
		e["hybrid"] = cd["hybrid"].map(func(c): return Data.COLOR_NAMES[c])
	if cd.has("pay"):
		e["pay"] = cd["pay"].map(func(pc): return [Data.COLOR_NAMES[pc[0]], pc[1]])
	if Data.is_charge(id, Data.MODE_SOUTH_PLUS):
		e["text"] = str(e["text"])
	out.append(e)
