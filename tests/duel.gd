extends SceneTree
## One foe of the climb against an army of its level, to tune the foe alone:
## godot --headless --path . -s tests/duel.gd -- orrery 3 STEADY 1 4     (foe, level from 1, style, first seed, how many)
## The army is the first one plus as many recruits as a run has by then.

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	await process_frame
	for n in int(args[4]):
		var run := RunState.begin(load("res://data/run/climb.tres"), int(args[3]) + n)
		run.level = int(args[1]) - 1
		var dice := run._dice("duel")
		for k in run.level: run._join(run.def.recruits[dice.randi() % run.def.recruits.size()])
		var way := run.routes()[0]
		way.foe = load("res://data/bosses/%s/%s.tres" % [args[0], args[0]])
		way.affixes.clear()
		var b: Battle = load("res://battle/battle.tscn").instantiate()
		b.def = run.battle_def(way)
		root.add_child(b)
		b.set_process(false)
		var broke: Array[String] = []
		b.boss.part_broke.connect(func(p: BossPart) -> void: broke.append("%s %.0f" % [p.def.id, b.clock.now]))
		b.boss.phase_began.connect(func(k: int) -> void: broke.append("phase%d %.0f" % [k, b.clock.now]))
		var before := run.men()
		var s := Captain.new(b, Captain.Style[args[2]]).play()
		run.after_battle(b, way)
		print("%s level %s %s seed %d: %s %.0f s, men %d>%d, core %.0f%%, to camp %.0f [%s] %s" % [args[0], args[1], args[2], run.seed_, "won" if b.won else "lost" if b.over else "no end", s, before, before - run.fallen, b.boss.part(&"CORE").share() * 100.0, b.boss.flat.distance_to(b.def.camp), ", ".join(broke), b.why])
		b.free()
	quit()
