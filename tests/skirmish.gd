extends SceneTree
## One enemy army against an army of the player, to tune armies alone:
## godot --headless --path . -s tests/skirmish.gd -- grey_levy 3 0 STEADY 1 4 brannoc
## (army, how many of its regiments, recruits, style, first seed, how many, hero or nothing)
## The army of the player is the first one plus as many recruits.

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	await process_frame
	for n in int(args[5]):
		var run := RunState.begin(load("res://data/run/climb.tres"), int(args[4]) + n, load("res://data/heroes/%s.tres" % args[6]) if args.size() > 6 else null)
		var dice := run._dice("skirmish")
		var recruits := run.hero.recruits if run.hero else run.def.recruits
		for k in int(args[2]): run._join(recruits[dice.randi() % recruits.size()])
		var b: Battle = load("res://battle/battle.tscn").instantiate()
		b.def = run.battle_def(run.routes()[0])
		b.def.boss = null
		b.def.enemy = load("res://data/armies/%s.tres" % args[0])
		b.def.enemy_size = int(args[1])
		root.add_child(b)
		b.set_process(false)
		var ran := [0, 0, 0] # ours, theirs, and theirs who came back
		for r in b.regiments: r.routed.connect(func() -> void: ran[0] += 1)
		for r in b.enemies:
			r.routed.connect(func() -> void: ran[1] += 1)
			r.rallied.connect(func() -> void: ran[2] += 1)
		var before := b.soldiers_left()
		var began := Time.get_ticks_msec()
		var s := Captain.new(b, Captain.Style[args[3]]).play()
		var theirs := 0
		for r in b.enemies: theirs += r.count()
		print("%s %s +%s %s seed %d %s: %s %.0f s, men %d>%d, enemies left %d, ran %d ours %d theirs, %d came back, %.2f ms a step" % [args[0], args[1], args[2], args[3], run.seed_, args[6] if args.size() > 6 else "", "won" if b.won else "lost" if b.over else "no end",
			s, before, b.soldiers_left(), theirs, ran[0], ran[1], ran[2], (Time.get_ticks_msec() - began) / (s * 30.0)])
		b.free()
	quit()
