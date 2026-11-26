extends SceneTree
## Dev tool: the Spell Books screen in Duelyst mode with a general picked, saved to
## user://shots/spellbooks_duelyst.png. Needs a window:
##   Godot --path . -s res://tools/spellbooks_shot.gd


func _initialize() -> void:
	GameConfig.play_mode = Data.MODE_DUELYST
	var sb: Node = load("res://scenes/spellbooks.tscn").instantiate()
	get_root().add_child(sb)
	for n in 10:
		await process_frame
	sb._on_new()
	sb._pick_general(12)  # Vaath the Immortal.
	for n in 10:
		await process_frame
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://shots"))
	await process_frame
	get_root().get_texture().get_image().save_png("user://shots/spellbooks_duelyst.png")
	print("ticked: ", sb._ticked().filter(func(n): return Data.CARDS[Data.card_id_any(n)].get("bloodbound", false)))
	var open := []
	for k in sb._head_buttons.size():
		if not sb._head_buttons[k].disabled:
			open.append(Data.DUELYST_GENERALS[k]["name"])
	print("pickable with Magmar: ", open)
	# Switching the faction to Vanar moves the general to Vanar's.
	sb._colors[0].select(Data.mode_colors(Data.MODE_DUELYST).find(Data.VANAR) + 1)
	sb._faction_changed()
	print("after Vanar: ", sb._general()["name"], ", Bloodbound ", sb._ticked().filter(func(n): return Data.CARDS[Data.card_id_any(n)].get("bloodbound", false)))
	quit()
