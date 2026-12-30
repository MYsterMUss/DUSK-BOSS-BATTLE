extends SceneTree
## Plays whole battles without a screen and prints how they end, to tune the numbers in data/:
## godot --headless --path . -s tests/tune.gd -- STEADY 1 3     (style, first seed, how many)

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var style: Captain.Style = Captain.Style[args[0]] if args.size() > 0 else Captain.Style.STEADY
	for n in int(args[2]) if args.size() > 2 else 1:
		var battle: Battle = load("res://battle/battle.tscn").instantiate()
		battle.def = battle.def.duplicate()
		battle.def.field_seed = (int(args[1]) if args.size() > 1 else 1) + n
		root.add_child(battle)
		await process_frame
		battle.set_process(false)
		var captain := Captain.new(battle, style)
		var began := Time.get_ticks_msec()
		var broken: Array[String] = []
		battle.boss.part_broke.connect(func(p: BossPart) -> void: broken.append("%s %.0f" % [p.def.id, battle.clock.now]))
		var runs := [0]
		for r in battle.regiments: r.routed.connect(func() -> void: runs[0] += 1)
		battle.boss.lost_balance.connect(func(p: BossPart) -> void: broken.append("(%s %.0f)" % [p.def.id, battle.clock.now]))
		var seconds := captain.play()
		print("%s seed %d: %s after %.0f s, %d soldiers left, %d fled, %d killed by friends, ran %d times, core %.0f%%, broke [%s], %.2f ms a step" % [args[0] if args else "STEADY", battle.def.field_seed, "won" if battle.won else "lost" if battle.over else "no end",
			seconds, battle.soldiers_left(), battle.fled, battle.killed_by_friends, runs[0], battle.boss.part(&"CORE").share() * 100.0, ", ".join(broken), (Time.get_ticks_msec() - began) / (seconds * 30.0)])
		battle.free()
	quit()
