extends SceneTree
## Dev tool: CPU difficulty check. Bot duels in Plus South+ between two levels (Bot.LEVEL_NAMES),
## both sides and several deck pairs; prints who won each and the totals. Headless:
##   Godot --headless --path . -s res://tools/bot_levels.gd -- 2 0   (levels for the two bots; default 2 1)

const DUELS := 6  # (A third number after the levels: how many.)
const MAX_FRAMES := 60 * 60 * 6  # 6 minutes of play at most.


func _initialize() -> void:
	Data.load_cards()
	var args := OS.get_cmdline_user_args()
	var a := int(args[0]) if args.size() > 0 else Bot.HARD
	var b := int(args[1]) if args.size() > 1 else Bot.MEDIUM
	var duels := int(args[2]) if args.size() > 2 else DUELS
	var wins := {a: 0, b: 0, -1: 0}
	var casters := []
	for k in 8:
		casters.append(Data.nth_selectable(k, Data.MODE_SOUTH_PLUS))
	for d in duels:
		var w := Sim.new()
		w.set_mode(Data.MODE_SOUTH_PLUS)
		# Side 0 is level a on even duels, b on odd ones.
		var lv := [a, b] if d % 2 == 0 else [b, a]
		w.s["bot_level"] = lv
		for i in 2:
			w.s["sel"][i]["wiz"] = casters[(d / 2 + i * 3) % casters.size()]
			Sim._apply_book(w.s["sel"][i])
		while w.s["phase"] != Sim.PH_RESULT and w.world_frame < MAX_FRAMES:
			w.input_history[w.world_frame] = PackedInt32Array([Bot.input(w, 0), Bot.input(w, 1)])
			w.tick()
		var win: int = int(w.s["winner"])
		var who: int = lv[win] if win >= 0 else -1
		wins[who] += 1
		print("duel %d: %s (%s) vs %s (%s) -> %s  life %d-%d  %ds" % [d,
			View.wiz_name(w.s["sel"][0]["wiz"]), Bot.LEVEL_NAMES[lv[0]], View.wiz_name(w.s["sel"][1]["wiz"]), Bot.LEVEL_NAMES[lv[1]],
			Bot.LEVEL_NAMES[who] if who >= 0 else "draw/time", w.s["players"][0]["life"], w.s["players"][1]["life"], w.world_frame / 60])
	print("%s %d, %s %d, no winner %d" % [Bot.LEVEL_NAMES[a], wins[a], Bot.LEVEL_NAMES[b], wins[b], wins[-1]])
	quit()
