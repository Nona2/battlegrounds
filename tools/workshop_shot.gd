extends Node
## Dev tool: opens the Card Workshop and saves screenshots to user://shots/ (a sorcery in the card
## form, then the Spell books mode). Run (needs a window): Godot --path . res://tools/workshop_shot.tscn

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://shots"))
	var ws: Node = load("res://scenes/workshop.tscn").instantiate()
	add_child(ws)
	await _settle()
	ws._type.select(1)
	ws._changed()
	await _settle()
	get_viewport().get_texture().get_image().save_png("user://shots/workshop_sorcery.png")
	ws._show_mode(true)
	ws._book_colors[0].select(4)
	ws._book_colors[1].select(5)
	ws._rebuild_book_list([])
	await _settle()
	get_viewport().get_texture().get_image().save_png("user://shots/workshop_books.png")
	print("Saved to ", ProjectSettings.globalize_path("user://shots"))
	get_tree().quit()


func _settle() -> void:
	for k in 12:
		await RenderingServer.frame_post_draw
