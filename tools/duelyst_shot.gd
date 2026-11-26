extends SceneTree
## Dev tool: a Duelyst-mode duel between two bots (generals and their units), screenshots saved to
## user://shots/duelyst_select.png, duelyst_duel.png and duelyst_spell.png. Needs a window:
##   Godot --path . -s res://tools/duelyst_shot.gd


func _initialize() -> void:
	Data.load_cards()
	var w := Sim.new()
	w.set_mode(Data.MODE_DUELYST)
	for i in 2:
		w.s["sel"][i]["wiz"] = Data.nth_selectable(i * 2, Data.MODE_DUELYST)
		Sim._apply_book(w.s["sel"][i])
	var view: View = load("res://scripts/view.gd").new()
	view.sim = w
	get_root().add_child(view)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://shots"))
	for n in 30:
		await process_frame
	get_root().get_texture().get_image().save_png("user://shots/duelyst_select.png")
	for sel in w.s["sel"]:
		sel["ready"] = true
	for f in 60 * 40:
		w.input_history[w.world_frame] = PackedInt32Array([Bot.input(w, 0), Bot.input(w, 1)])
		w.tick()
	# Enabled cards (the draw mechanic): P1's first card on the open page, twice, so its glow and badge show.
	var p1: Dictionary = w.s["players"][0]
	var page_cards: Array = p1["book"][p1["menu"]] if p1["menu"] >= 0 and p1["menu"] < 3 else p1["book"][1]
	var shown_id: int = page_cards[mini(p1["page"] * Data.SLOTS, page_cards.size() - 1)] if not page_cards.is_empty() else -1
	if shown_id >= 0:
		p1["enabled"] = [shown_id, shown_id]
		p1["en_last"] = [shown_id, w.s["frame"] - 20]
	for n in 10:
		await process_frame
	get_root().get_texture().get_image().save_png("user://shots/duelyst_duel.png")
	# A spell's animation (Circle of Life on the closest enemy, Earth Sphere on the caster).
	for art in ["Sunstone Bracers", "Arclyte Regalia"]:
		w._resolve(0, w.s["players"][0], Data.card_id(art))  # Artifacts: boxes under the life panel.
	for k in 3:
		w._spawn_egg(Data.card_id("Rex"), 0, (180 + k * 50) * Sim.ONE, (200 + k * 60) * Sim.ONE)  # Eggs.
	for spell in ["Circle of Life", "Saberspine Seal"]:
		w._resolve(0, w.s["players"][0], Data.card_id(spell))
	# P1 mid-cast (arms up) for the shot.
	var p0: Dictionary = w.s["players"][0]
	p0["cast"] = Data.card_id("Tempest")
	p0["cast_t"] = 30
	p0["cast_len"] = 90
	for n in 14:
		w.input_history[w.world_frame] = PackedInt32Array([0, 0])
		w.tick()
	p0["cast"] = Data.card_id("Tempest")
	p0["cast_t"] = 40
	p0["cast_len"] = 90
	for n in 4:
		await process_frame
	get_root().get_texture().get_image().save_png("user://shots/duelyst_spell.png")
	quit()
