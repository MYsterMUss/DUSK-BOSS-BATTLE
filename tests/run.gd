extends SceneTree
## godot --headless --path . -s tests/run.gd            all tests
## godot --headless --path . -s tests/run.gd -- orders  only the files whose name contains "orders"
## Runs every function called test_... in tests/test_*.gd. Ends with exit code 1 when one fails.
## An error that the engine reports during a test counts as a failure, too.

class Errors extends Logger:
	var seen: Array[String] = []

	func _log_error(_function: String, file: String, line: int, code: String, rationale: String, _editor: bool, type: int, _traces: Array[ScriptBacktrace]) -> void:
		if type != ERROR_TYPE_WARNING: seen.append("%s (%s:%d)" % [rationale if rationale else code, file.get_file(), line])

var _errors := Errors.new()

var _failed := 0
var _now := ""


func check(ok: bool, what: String) -> void:
	if ok: return
	_failed += 1
	printerr("    FAILED  %s: %s" % [_now, what])


## A battle that only moves when the test says so.
func battle(field_seed := 1) -> Battle:
	var b: Battle = load("res://battle/battle.tscn").instantiate()
	b.def = b.def.duplicate()
	b.def.field_seed = field_seed
	root.add_child(b)
	b.set_process(false)
	return b


## The army of the player against the first regiments of an enemy army.
func army_battle(army: String, size: int, field_seed := 1) -> Battle:
	var def: BattleDef = load("res://data/battles/meadow_army.tres").duplicate()
	def.enemy = load("res://data/armies/%s.tres" % army)
	def.enemy_size = size
	def.field_seed = field_seed
	return _battle_of(def)


## Regiments that stand side by side, whatever they are.
class Row extends ArmyDef:
	func line_up(_size: int, at: Vector2) -> Array[RegimentPlacement]:
		var out: Array[RegimentPlacement] = []
		_stand(regiments, at, out)
		return out

	static func of(files: Array) -> Row:
		var row := Row.new()
		row.title = "A row"
		for f: String in files: row.regiments.append(load("res://data/regiments/%s.tres" % f))
		return row


## A few regiments on each side, their front ranks this far apart. No enemy commander thinks.
func skirmish(mine: Array, theirs: Array, gap := 40.0) -> Battle:
	var def: BattleDef = load("res://data/battles/meadow_army.tres").duplicate()
	def.army = Row.of(mine).line_up(0, Vector2(0, gap * 0.5))
	def.enemy = Row.of(theirs)
	def.enemy_at = Vector2(0, -gap * 0.5)
	var b := _battle_of(def)
	b.enemy_commander = null
	return b


func _battle_of(def: BattleDef) -> Battle:
	var b: Battle = load("res://battle/battle.tscn").instantiate()
	b.def = def
	root.add_child(b)
	b.set_process(false)
	return b


func run(b: Battle, seconds: float) -> void:
	for i in int(seconds * 30.0): b.tick(1.0 / 30.0)


## Runs until something is true. False when it takes too long.
func until(b: Battle, done: Callable, limit := 60.0) -> bool:
	for i in int(limit * 30.0):
		if done.call(): return true
		b.tick(1.0 / 30.0)
	return done.call()


func _initialize() -> void:
	OS.add_logger(_errors)
	await process_frame
	var only := OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() else ""
	var count := 0
	for file in DirAccess.get_files_at("res://tests"):
		if not file.begins_with("test_") or not file.ends_with(".gd") or only and not only in file: continue
		var script := load("res://tests/" + file) as GDScript
		if script == null or not script.can_instantiate(): # without this the program would never end
			_now = file
			check(false, "it does not compile")
			continue
		var suite: Object = script.new()
		for m in suite.get_method_list():
			if not (m.name as String).begins_with("test_"): continue
			_now = m.name.trim_prefix("test_").replace("_", " ")
			var before := _failed
			_errors.seen.clear()
			await suite.call(m.name, self)
			for e in _errors.seen.slice(0, 3): check(false, "engine error: " + e)
			for child in root.get_children(): if child is Battle: child.free()
			count += 1
			print("%s  %s" % ["ok    " if _failed == before else "FAILED", _now])
	print("%d tests, %d checks failed" % [count, _failed])
	quit(1 if _failed or count == 0 else 0)
