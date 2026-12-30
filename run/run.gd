class_name Run
extends Node
## The game around the battles: title, choice of the way, the fight, rewards and the end. RunState holds the rules and the army,
## this only shows it and saves after every step.

const BATTLE := preload("res://battle/battle.tscn")
const INK := Color(0.102, 0.063, 0.086)

@export var def: RunDef
@export var save_path := "user://climb.json"

@onready var screen: CanvasLayer = $Screen
@onready var mountain: Mountain = %Mountain
@onready var title: Label = %Title
@onready var line: Label = %Line
@onready var choices: HBoxContainer = %Choices
@onready var army: HFlowContainer = %Army
@onready var boons: Label = %Boons

var state: RunState
var battle: Battle
var best := 0
var wins := 0

var _saved: RunState


func _ready() -> void:
	_load()
	show_title()


# ---- screens ----

func show_title() -> void:
	mountain.show_level(0, def.levels())
	_write("The Climb", "Six levels up, one army, no second chance. The giant waits at the top.")
	_clear()
	if _saved:
		var men := _saved.men()
		_card("Go on", "Level %d of %d" % [_saved.level + 1, def.levels()], ["%d men in %d regiments" % [men, _saved.troops.size()]], func() -> void: resume(_saved))
	var story: Array[String] = ["A new army and a new way up."]
	if best > 0: story.append("Best so far: level %d" % best)
	if wins > 0: story.append("Giants felled: %d" % wins)
	_card("New climb", "Ends the saved one" if _saved else "", story, func() -> void: start(randi() % 1000000))
	for c: Button in choices.get_children(): c.custom_minimum_size.y = 190 # leaves room for the help
	_show_army(null)
	_help()


func start(seed_: int) -> void:
	resume(RunState.begin(def, seed_))


func resume(from: RunState) -> void:
	state = from
	_save()
	show_stage()


func show_stage() -> void:
	screen.show()
	mountain.show_level(state.level, def.levels(), state.stage == RunState.Stage.WON)
	_clear()
	match state.stage:
		RunState.Stage.ROUTE: _show_routes()
		RunState.Stage.REWARD: _show_rewards()
		_: _show_end()
	_show_army(state)


func _show_routes() -> void:
	_write("The top" if state.is_last_level() else "Level %d of %d" % [state.level + 1, def.levels()], "There is no way around it." if state.is_last_level() else "Choose your way up.")
	for route in state.routes():
		var facts: Array[String] = []
		if route.kind == RunState.Kind.CAMP:
			facts = ["No fight and no reward.", "%d%% of the fallen come back." % roundi(def.camp_heal * 100)]
			_card("Camp", "Rest", facts, func() -> void: rest())
			continue
		facts.append(route.foe.epithet + ".")
		if route.foe.hint: facts.append(route.foe.hint)
		for a in route.affixes: facts.append("%s: %s" % [a.title, a.text])
		if route.kind == RunState.Kind.ELITE: facts.append("%d%% more health." % roundi((def.elite_health - 1.0) * 100))
		var pay := {RunState.Kind.FIGHT: "%d reward" % def.picks, RunState.Kind.ELITE: "Elite, %d rewards" % def.elite_picks, RunState.Kind.BOSS: "Final boss"}
		_card(route.title(), pay[route.kind], facts, func() -> void: fight(route), route.foe)


func _show_rewards() -> void:
	_write("Victory", "%d men are left. Take %s." % [state.men(), "one" if state.picks_left == 1 else "one, then another"])
	for r in state.rewards():
		_card(r.title(), "Trophy" if r.boon and r.boon == state.trophy else "Boon" if r.boon else "New regiment" if r.recruit else "Healing", [r.text()], func() -> void: take(r))


func _show_end() -> void:
	var won := state.stage == RunState.Stage.WON
	_write("The giant has fallen" if won else "The climb is over", "%d fights won, %d men lost on the way, %d walk home." % [state.kills, state.fallen, state.men()] if won
		else "The army broke on level %d of %d. %d fights won, %d men lost." % [state.level + 1, def.levels(), state.kills, state.fallen])
	_card("New climb", "", ["A new army and a new way up."], func() -> void: start(randi() % 1000000))
	_card("Title", "", ["Back to the foot of the mountain."], show_title)


# ---- what the player does ----

func rest() -> void:
	state.camp()
	_save()
	show_stage()


func take(r: RunState.Reward) -> void:
	state.take(r)
	_save()
	show_stage()


func fight(route: RunState.Route) -> void:
	if battle: return
	screen.hide()
	battle = BATTLE.instantiate()
	battle.def = state.battle_def(route)
	battle.ended.connect(_on_ended.bind(route))
	battle.left.connect(_on_left)
	add_child(battle)
	battle.said.emit("Level %d of %d. Place your army, then start." % [state.level + 1, def.levels()])


## Saved at once, so closing the game does not undo a defeat.
func _on_ended(_won: bool, route: RunState.Route) -> void:
	state.after_battle(battle, route)
	best = maxi(best, state.level + 1)
	if state.stage == RunState.Stage.WON: wins += 1
	_save()


func _on_left() -> void:
	battle.queue_free()
	await battle.tree_exited
	battle = null
	show_stage()


func _unhandled_key_input(event: InputEvent) -> void:
	if battle or not event is InputEventKey or not event.pressed or event.echo: return
	var n: int = event.physical_keycode - KEY_1
	if n < 0 or n >= choices.get_child_count(): return
	get_viewport().set_input_as_handled()
	(choices.get_child(n) as Button).pressed.emit()


# ---- drawing ----

func _help() -> void:
	const LINES: Array[String] = ["Choose regiments with a click, a box or 1 to 0.", "Right-drag draws their front line. Right-click moves them.",
		"Click a ring on the foe to attack that part. Break what covers the core.", "Leave the red ground before the blow lands.", "Space pauses, and orders still count.",
		"Z X C V B change the formation.", "Keep the turquoise standard close: it rallies those who run.", "The dead stay dead. Men who ran come back after a victory."]
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 270
	box.add_theme_constant_override("separation", 8)
	army.add_child(box)
	for l in LINES: _text(box, l, 20, Color(1.0, 0.95, 0.80)).custom_minimum_size.x = 820

func _write(big: String, small: String) -> void:
	title.text = big
	line.text = small


func _clear() -> void:
	for c in choices.get_children():
		choices.remove_child(c)
		c.queue_free()


func _card(big: String, small: String, facts: Array[String], does: Callable, foe: BossDef = null) -> void:
	var b := Button.new()
	b.custom_minimum_size = Vector2(262, 372)
	b.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(does)
	choices.add_child(b)
	var lines := VBoxContainer.new()
	lines.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 14)
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines.add_theme_constant_override("separation", 6)
	b.add_child(lines)
	if foe: lines.add_child(_portrait(foe))
	_text(lines, big, 28)
	if small: _text(lines, small, 20, Color(0.70, 0.16, 0.30))
	for f in facts: _text(lines, f, 19)
	var key := _text(b, str(choices.get_child_count()), 18, Color(0.45, 0.36, 0.30))
	key.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 10)


func _text(into: Control, text: String, size_: int, colour := INK) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", size_)
	l.add_theme_color_override("font_color", colour)
	l.add_theme_constant_override("outline_size", 0)
	if into is VBoxContainer: l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	into.add_child(l)
	return l


## The foe itself, seen once by a camera of its own.
func _portrait(foe: BossDef) -> Control:
	var frame := SubViewportContainer.new()
	frame.custom_minimum_size = Vector2(234, 150)
	frame.stretch = true
	frame.stretch_shrink = 2
	frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var view := SubViewport.new()
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	frame.add_child(view)
	var air := WorldEnvironment.new()
	air.environment = Environment.new()
	air.environment.background_mode = Environment.BG_COLOR
	air.environment.background_color = Color(0.30, 0.22, 0.34)
	view.add_child(air)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 35, 0)
	view.add_child(sun)
	var body := foe.scene.instantiate()
	view.add_child(body)
	var high := 0.0
	for b: Node in body.find_children("*", "MeshInstance3D", true, false): if b is StoneBlock: high = maxf(high, _height_of(b, body) + b.size.y * 0.5)
	var camera := Camera3D.new()
	camera.fov = 30.0
	view.add_child(camera)
	camera.look_at_from_position(Vector3(0.75, 0.55, 2.1) * high + Vector3(0, high * 0.3, 0), Vector3(0, high * 0.5, 0))
	return frame


## The frame is not in the tree yet, so nothing knows its global place.
func _height_of(node: Node3D, root: Node) -> float:
	var at := Vector3.ZERO
	var n: Node = node
	while n != root:
		at = (n as Node3D).transform * at
		n = n.get_parent()
	return at.y


func _show_army(from: RunState) -> void:
	for c in army.get_children(): c.queue_free()
	boons.text = ""
	if from == null: return
	for t in from.troops:
		var s: Button = preload("res://ui/sign.tscn").instantiate()
		s.custom_minimum_size = Vector2(158, 50)
		s.mouse_filter = Control.MOUSE_FILTER_IGNORE
		army.add_child(s)
		(s.get_node("%Text") as Label).text = t.def.title + (" +%d" % t.experience if t.experience > 0 else "")
		(s.get_node("%Number") as Label).text = str(t.men)
		(s.get_node("%Bar") as SegmentBar).fill = Ramp.colour(t.def.cloth, 5)
		(s.get_node("%Bar") as SegmentBar).share = float(t.men) / from.full(t)
	var names: Array[String] = []
	for b in from.boons: if not b.title in names: names.append(b.title)
	boons.text = "Boons: " + ", ".join(names.map(func(n: String) -> String: return n + (" x2" if from.boons.filter(func(b: BoonDef) -> bool: return b.title == n).size() > 1 else ""))) if names else ""


# ---- save ----

func _save() -> void:
	_saved = null if state == null or state.has_ended() else state
	var file := FileAccess.open(save_path, FileAccess.WRITE)
	if file == null: return push_warning("The climb cannot be saved: %s" % error_string(FileAccess.get_open_error()))
	file.store_string(JSON.stringify({ best = best, wins = wins, run = _saved.to_dict() if _saved else null }))


func _load() -> void:
	if not FileAccess.file_exists(save_path): return
	var json := JSON.new() # its parse() stays quiet about a damaged file
	if json.parse(FileAccess.get_file_as_string(save_path)) != OK or not json.data is Dictionary: return
	best = int(json.data.get("best", 0))
	wins = int(json.data.get("wins", 0))
	if json.data.get("run") is Dictionary: _saved = RunState.from_dict(def, json.data.run)
