extends SceneTree
## Dev tool: Spell Books' Edit Spellbook screen (Plus South+, the first caster, 0731RG if there),
## saved to user://shots/edit_spellbook*.png. Needs a window:
##   Godot --path . -s res://tools/edit_spellbook_shot.gd        (-- --duelyst: Duelyst mode's first caster)


func _initialize() -> void:
	var duelyst := "--duelyst" in OS.get_cmdline_user_args()
	GameConfig.play_mode = Data.MODE_DUELYST if duelyst else Data.MODE_SOUTH_PLUS
	var sb: Node = load("res://scenes/spellbooks.tscn").instantiate()
	get_root().add_child(sb)
	for n in 5:
		await process_frame
	for i in sb._shown.size():
		if str(sb._casters[sb._shown[i]].get("name", "")) == "0731RG":
			sb._select(i)
	if duelyst:
		sb._select(0)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://shots"))
	var tag := "_duelyst" if duelyst else ""
	await _shot("user://shots/edit_spellbook%s_setup.png" % tag)
	sb._open_editor()
	sb._pick_slot(1, 0)
	await _shot("user://shots/edit_spellbook%s.png" % tag)
	# Move a sorcery onto X of page 1: pick the last one and move it left to the front.
	var q: Array = sb._pages[0]
	print("sorceries before: ", q.map(func(id): return Data.CARDS[id]["n"]))
	sb._pick_slot(0, 0)
	sb._sel_idx = q.size() - 1
	for k in q.size():
		sb._move(-1)
	print("sorceries after:  ", sb._pages[0].map(func(id): return Data.CARDS[id]["n"]))
	sb._pick_pool(0)
	await _shot("user://shots/edit_spellbook%s_pool.png" % tag)
	print(sb._summary.text)
	# Every caster of this mode loads all its saved cards.
	for i in sb._shown.size():
		var e: Dictionary = sb._casters[sb._shown[i]]
		sb._select(i)
		print("%s: saved %d, loaded %d" % [e.get("name", "?"), e.get("cards", []).size(), sb._ticked().size()])
	quit()


func _shot(path: String) -> void:
	for n in 4:
		await process_frame
	get_root().get_texture().get_image().save_png(path)
