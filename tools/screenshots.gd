extends Node
## Dev tool: plays a duel between two bots and saves screenshots at set frames to
## user://shots/ (the colour select screen, the duel, then the title menu).
## Run (needs a window, not --headless):
##   Godot --path . res://tools/screenshots.tscn

const FRAMES := [150, 4200, 7800, 9600]

var _game: Node
var _done := 0


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://shots"))
	GameConfig.mode = GameConfig.Mode.SOLO
	if "--southplus" in OS.get_cmdline_user_args():
		GameConfig.play_mode = Data.MODE_SOUTH_PLUS  # (`-- --southplus`: a Plus South+ duel.)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--court="):
			GameConfig.court = int(a.substr(8))  # (`-- --court=2`: that court's colours.)
	_game = load("res://scenes/game.tscn").instantiate()
	_game.set_physics_process(false)
	add_child(_game)


func _process(_delta: float) -> void:
	if _done == FRAMES.size():
		_game.queue_free()
		add_child(load("res://scenes/menu.tscn").instantiate())
		_done += 1
		return
	if _done > FRAMES.size():
		for k in 5:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("user://shots/menu.png")
		print("Screenshots in ", ProjectSettings.globalize_path("user://shots"))
		get_tree().quit()
		set_process(false)
		return
	var sim: Sim = _game.sim
	var target: int = FRAMES[_done]
	while sim.world_frame < target:
		var ins := PackedInt32Array([Bot.input(sim, 0), Bot.input(sim, 1)])
		if sim.s["phase"] == Sim.PH_RESULT and sim.world_frame % 8 == 0:
			ins[0] = InputBits.BTN_A
		sim.input_history[sim.world_frame] = ins
		sim.tick()
	for k in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("user://shots/f%05d.png" % sim.world_frame)
	_done += 1
