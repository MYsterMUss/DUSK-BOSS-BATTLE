extends SceneTree
## Plays whole runs without a screen and prints how far they get, to tune data/run/climb.tres:
## godot --headless --path . -s tests/climb.gd -- STEADY 1 3 brannoc     (style, first seed, how many, hero or nobody)

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var style: Captain.Style = Captain.Style[args[0]] if args.size() > 0 else Captain.Style.STEADY
	await process_frame
	for n in int(args[2]) if args.size() > 2 else 1:
		var run := RunState.begin(load("res://data/run/climb.tres"), (int(args[1]) if args.size() > 1 else 1) + n, (load("res://data/run/climb.tres") as RunDef).hero(StringName(args[3])) if args.size() > 3 else null)
		var story: Array[String] = []
		while not run.has_ended(): story.append(Captain.climb(self, run, style))
		print("%s %srun %d: %s on level %d, %d men, %d regiments | %s" % [args[0] if args else "STEADY", run.hero.id + " " if run.hero else "", run.seed_, "WON" if run.stage == RunState.Stage.WON else "lost", run.level + 1, run.men(), run.troops.size(), " | ".join(story)])
	quit()
