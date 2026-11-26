extends SceneTree
## Dev tool: a staged duel with creatures that show each keyword visual (wings, divine shield,
## keyword icons, trample dust), saved to user://shots/keywords.png. Needs a window:
##   Godot --path . -s res://tools/kw_shot.gd


func _initialize() -> void:
	Data.load_cards()
	var w := Sim.new()
	w.set_mode(Data.MODE_NEW)
	w.s["sel"][0]["wiz"] = 0
	w.s["sel"][1]["wiz"] = 1
	for sel in w.s["sel"]:
		sel["order"] = [Data.GREEN]
		sel["colors"] = 1 << Data.GREEN
		sel["ready"] = true
	while w.s["phase"] != Sim.PH_FIGHT:
		w.tick()
	var p: Dictionary = w.s["players"][0]
	var spots := [[300, 200], [300, 330], [450, 200], [450, 330], [600, 260]]
	var names := ["Rushwood Elemental", "Divinity of Pride", "White Knight", "Trestle Troll", "Shivan Dragon"]
	for k in names.size():
		var id := Data.card_id(names[k])
		if id < 0:
			continue
		w._spawn_creature(id, 0, spots[k][0] * 256, spots[k][1] * 256, 0, spots[k][1] * 256)
		var c: Dictionary = w.s["cr"].back()
		c["st"] = Sim.CR_MOVE if k == 0 else Sim.CR_FORM
		c["form"] = 1
		c["st_t"] = 5
	var view: View = load("res://scripts/view.gd").new()
	view.sim = w
	get_root().add_child(view)
	for n in 40:
		await process_frame
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://shots"))
	get_root().get_texture().get_image().save_png("user://shots/keywords.png")
	quit()
