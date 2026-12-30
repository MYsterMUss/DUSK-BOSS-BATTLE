class_name Run
extends Node
## The game around the battles: title, choice of the way, the fight, rewards and the end. RunState holds the rules and the army,
## this only shows it and saves after every step.

const BATTLE := preload("res://battle/battle.tscn")
const CARD := preload("res://ui/card.tscn")
const UI := preload("res://ui/kit.gd")

@export var def: RunDef
## The fight that the title offers alone.
@export var single: BattleDef
@export var save_path := "user://climb.json"

@onready var screen: CanvasLayer = $Screen
@onready var way_up: WayUp = %WayUp
@onready var title: Label = %Title
@onready var line: Label = %Line
@onready var facts: HBoxContainer = %Facts
@onready var choices: VBoxContainer = %Choices
@onready var army: HBoxContainer = %Army
@onready var boons: HBoxContainer = %Boons
@onready var heroes: HBoxContainer = %Heroes

var state: RunState
var battle: Battle
var best := 0
var wins := 0
## Giants felled by each hero.
var wins_by: Dictionary = {}

var _saved: RunState
var _helps := false
## What happens with the hero the player chooses.
var _then: Callable


func _ready() -> void:
	way_up.names = def.names
	way_up.chosen.connect(_choose)
	way_up.pointed.connect(_light)
	_load()
	show_title()


# ---- screens ----

func show_title() -> void:
	state = null
	way_up.show_level(_saved.level if _saved else 0, def.levels(), [], _saved.path if _saved else ([] as Array[StringName]))
	_write("DUSK", "One army. Six levels up. No second chance.")
	_clear()
	if _saved: _row("Go on", "Level %d, %s" % [_saved.level + 1, def.names[_saved.level]], ["%d men in %d regiments" % [_saved.men(), _saved.troops.size()]], func() -> void: resume(_saved), Glyphs.of(&"camp"))
	var story := "A new army and a new way up."
	if best > 0: story += " Best so far: level %d." % best
	if wins > 0: story += " Giants felled: %d." % wins
	_row("New climb", "Ends the saved one" if _saved else "", [story], func() -> void: show_heroes(func(h: HeroDef) -> void: start(randi() % 100000, h)), Glyphs.of(&"trilith"))
	_row("Single battle", "", ["The full army against the Trilith, outside of any climb."], func() -> void: show_heroes(fight_alone), Glyphs.of(&"dolmen"))
	_row("How to play", "", HELP if _helps else (["Orders, formations and what kills you."] as Array[String]), _toggle_help, Glyphs.of(&"unknown"))
	_show_army(null)


const HELP: Array[String] = ["Choose regiments with a click, a box or 1 to 0. Right-drag draws their front line.",
	"Click a ring on the foe to attack that part. Leave the red ground before the blow lands.",
	"Space pauses, and orders still count. Z X C V B change the formation. R T F G are the commands of your hero.",
	"Keep your hero close and alive: without one there are no commands. The dead stay dead."]


func _toggle_help() -> void:
	_helps = not _helps
	show_title()


## Four people, one choice. `then` gets the hero.
func show_heroes(then: Callable) -> void:
	_then = then
	_clear()
	_write("Who leads?", "Each people has its own army, commands and way to win.")
	way_up.hide()
	heroes.show()
	for h in def.heroes: _hero_card(h)


func start(seed_: int, hero: HeroDef = null) -> void:
	resume(RunState.begin(def, seed_, hero))


func resume(from: RunState) -> void:
	state = from
	_save()
	show_stage()


func show_stage() -> void:
	screen.show()
	_clear()
	_fact("Climb", str(state.seed_), UI.PAPER)
	_fact("Level", "%d / %d" % [state.level + 1, def.levels()], UI.GOLD)
	_fact("Men", str(state.men()), UI.ICE)
	_fact("Fallen", str(state.fallen), UI.ALERT)
	var glyphs: Array[StringName] = []
	if state.stage == RunState.Stage.ROUTE: for w in state.routes(): glyphs.append(&"camp" if w.kind == RunState.Kind.CAMP else w.foe.id)
	_show_leader(state.hero)
	way_up.flag = Ramp.colour(state.hero.colour, 5) if state.hero else WayUp.FLAG
	way_up.show_level(state.level, def.levels(), glyphs, state.path, state.stage == RunState.Stage.WON)
	match state.stage:
		RunState.Stage.ROUTE: _show_routes()
		RunState.Stage.REWARD: _show_rewards()
		_: _show_end()
	_show_army(state)


func _show_routes() -> void:
	_write(def.names[state.level], "There is no way around it." if state.is_last_level() else "Choose your way up.")
	for route in state.routes():
		if route.kind == RunState.Kind.CAMP:
			_row("Camp", "Rest", ["No fight and no reward. %d%% of the fallen come back." % roundi(def.camp_heal * 100)], rest, Glyphs.of(&"camp"))
			continue
		var told: Array[String] = [route.foe.hint]
		for a in route.affixes: told.append("%s: %s" % [a.title, a.text])
		var pay := {RunState.Kind.FIGHT: "%d reward" % def.picks, RunState.Kind.ELITE: "Elite, %d%% more health, %d rewards" % [roundi((def.elite_health - 1.0) * 100), def.elite_picks], RunState.Kind.BOSS: "Final boss"}
		_row(route.title(), pay[route.kind], told, func() -> void: fight(route), null, route.foe)


func _show_rewards() -> void:
	_write("Victory", "Take one." if state.picks_left == 1 else "Take one, then another.")
	for r in state.rewards():
		var is_trophy := r.boon != null and r.boon == state.trophy
		var colour := Ramp.colour(r.recruit.cloth, 5) if r.recruit else UI.GOLD if is_trophy else UI.ALERT if r.boon else UI.ICE
		_row(r.title(), "Trophy" if is_trophy else "Only for %s" % state.hero.title if state.hero and r.boon in state.hero.boons else "Boon" if r.boon else "New regiment" if r.recruit else "Healing", [r.text()], func() -> void: take(r), _soldier(r.recruit) if r.recruit else _badge(colour, 0 if r.boon else 1))


func _show_end() -> void:
	var won := state.stage == RunState.Stage.WON
	_write("The giant has fallen" if won else "The climb is over", "%d fights won. %d men walk home." % [state.kills, state.men()] if won
		else "Level %d of %d. %d fights won." % [state.level + 1, def.levels(), state.kills])
	_row("New climb", "", ["A new army and a new way up."], func() -> void: show_heroes(func(h: HeroDef) -> void: start(randi() % 100000, h)), Glyphs.of(&"trilith"))
	_row("The same climb again", "Number %d" % state.seed_, ["The same foes and offers, from the first level."], func() -> void: start(state.seed_, state.hero), Glyphs.of(&"unknown"))
	_row("Title", "", ["Back to the foot of the mountain."], show_title, Glyphs.of(&"camp"))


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
	_open(state.battle_def(route))
	battle.ended.connect(_on_ended.bind(route))
	battle.said.emit("Level %d of %d. Place your army, then start." % [state.level + 1, def.levels()])


func fight_alone(hero: HeroDef = null) -> void:
	if battle: return
	_open(hero.lead(single) if hero else single)
	battle.said.emit("Place your army, then start.")


func _open(with: BattleDef) -> void:
	screen.hide()
	_clear() # the portraits would be drawn behind the battle
	battle = BATTLE.instantiate()
	battle.def = with
	battle.left.connect(_on_left)
	add_child(battle)


## Saved at once, so closing the game does not undo a defeat.
func _on_ended(_won: bool, route: RunState.Route) -> void:
	state.after_battle(battle, route)
	best = maxi(best, state.level + 1)
	if state.stage == RunState.Stage.WON:
		wins += 1
		if state.hero: wins_by[String(state.hero.id)] = int(wins_by.get(String(state.hero.id), 0)) + 1
	_save()


func _on_left() -> void:
	battle.queue_free()
	await battle.tree_exited
	battle = null
	screen.show()
	if state: show_stage()
	else: show_title()


func _choose(way: int) -> void:
	if way < choices.get_child_count(): (choices.get_child(way) as Button).pressed.emit()


func _unhandled_key_input(event: InputEvent) -> void:
	if battle or not event is InputEventKey or not event.pressed or event.echo: return
	if heroes.visible:
		var k: int = event.physical_keycode - KEY_1
		if event.physical_keycode == KEY_ESCAPE: _close_heroes()
		elif k >= 0 and k < heroes.get_child_count(): (heroes.get_child(k) as Button).pressed.emit()
		else: return
		return get_viewport().set_input_as_handled()
	var n: int = event.physical_keycode - KEY_1
	if n < 0 or n >= choices.get_child_count(): return
	get_viewport().set_input_as_handled()
	_choose(n)


# ---- drawing ----

func _write(big: String, small: String) -> void:
	title.text = big
	line.text = small


func _clear() -> void:
	for c: Control in [%Leader, heroes]: c.hide()
	way_up.show()
	for box: Node in [choices, facts, army, boons, heroes]:
		for c in box.get_children():
			box.remove_child(c)
			c.queue_free()


func _close_heroes() -> void:
	if state and state.has_ended(): show_stage()
	else: show_title()


func _show_leader(hero: HeroDef) -> void:
	(%Leader as Control).visible = hero != null
	if hero == null: return
	(%Face as TextureRect).texture = hero.face_picture()
	(%LeaderName as Label).text = hero.title
	(%LeaderOf as Label).text = hero.faction


func _hero_card(h: HeroDef) -> void:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size.x = 240
	b.clip_contents = true
	b.pressed.connect(func() -> void: _then.call(h))
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	heroes.add_child(b)
	var lines := VBoxContainer.new()
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines.add_theme_constant_override("separation", 1)
	lines.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
	b.add_child(lines)
	var image := TextureRect.new()
	image.texture = h.portrait()
	image.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	image.custom_minimum_size.y = 200
	image.size_flags_vertical = Control.SIZE_EXPAND_FILL
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	image.modulate = Color(0.86, 0.84, 0.9)
	b.mouse_entered.connect(func() -> void: image.modulate = Color.WHITE)
	b.mouse_exited.connect(func() -> void: image.modulate = Color(0.86, 0.84, 0.9))
	lines.add_child(image)
	var colour := Ramp.colour(h.colour, 5)
	b.add_theme_stylebox_override("normal", UI.box(UI.PANEL, colour.darkened(0.2), 2))
	b.add_theme_stylebox_override("hover", UI.box(Color("343047"), colour, 3))
	var edge := ColorRect.new()
	edge.color = colour
	edge.custom_minimum_size.y = 4
	edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines.add_child(edge)
	var name_ := _text(lines, h.title, 34, UI.PAPER)
	name_.custom_minimum_size.y = 34
	var won := int(wins_by.get(String(h.id), 0))
	_text(lines, "%s, %s%s" % [h.epithet.replace("The ", "the "), h.faction, ". Won %d" % won if won else ""], 18, colour.lightened(0.25))
	_wrapped(lines, h.text, 18, UI.FAINT, 3)
	for k in h.powers.size(): _text(lines, "%s  %s" % [OS.get_keycode_string(Commander.POWERS[k]), h.powers[k].title], 18, UI.ICE)
	var men: Array[String] = []
	for r in h.start: men.append(r.title)
	_wrapped(lines, ", ".join(men), 17, UI.PAPER, 2)
	b.tooltip_text = "%s: %s\n%s" % [h.gift.title, h.gift.text, "\n".join(h.powers.map(func(p: PowerDef) -> String: return "%s: %s" % [p.title, p.text]))]
	_key_plate(b, heroes.get_child_count(), Vector2(12, 12))


## Takes the room of so many lines even when it needs fewer, so cards beside each other line up.
func _wrapped(into: Control, text: String, size_: int, colour: Color, room: int) -> void:
	var l := _text(into, text, size_, colour)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(10, room * (size_ + 3))


## The sign on the mountain and its row light up together.
func _light(way: int) -> void:
	for k in choices.get_child_count(): (choices.get_child(k) as Button).set_pressed_no_signal(k == way)


func _fact(name_: String, value: String, colour: Color) -> void:
	if facts.get_child_count() > 0:
		var rule := ColorRect.new()
		rule.color = UI.LINE
		rule.custom_minimum_size = Vector2(1, 42)
		rule.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		facts.add_child(rule)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", -5)
	facts.add_child(box)
	for one: Array in [[name_.to_upper(), 18, UI.FAINT], [value, 35, colour]]: _text(box, one[0], one[1], one[2]).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


## A small plate with the number that chooses the same.
func _key_plate(into: Control, number: int, at := Vector2.ZERO) -> Label:
	var plate := UI.label(into, str(number), Rect2(at, Vector2(24, 24)), 19, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	plate.custom_minimum_size = Vector2(24, 24)
	plate.add_theme_stylebox_override("normal", UI.box(UI.INK, UI.LINE))
	return plate


func _row(big: String, small: String, told: Array[String], does: Callable, picture: Texture2D = null, foe: BossDef = null) -> void:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.toggle_mode = true
	b.pressed.connect(does)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var number := choices.get_child_count()
	b.mouse_entered.connect(func() -> void: way_up.hot = number)
	b.mouse_exited.connect(func() -> void: way_up.hot = -1)
	choices.add_child(b)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 14)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	b.add_child(row)
	if foe: row.add_child(_portrait(foe))
	elif picture:
		var image := TextureRect.new()
		image.texture = picture
		image.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.custom_minimum_size = Vector2(90, 60)
		image.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(image)
	var lines := VBoxContainer.new()
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	lines.add_theme_constant_override("separation", -1)
	row.add_child(lines)
	_text(lines, big, 29, UI.PAPER)
	if small: _text(lines, small, 18, UI.GOLD)
	for f in told: if f: _text(lines, f, 18, UI.FAINT)
	_key_plate(row, number + 1).size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	# a button does not grow with what is inside it
	var fit := func() -> void: b.custom_minimum_size.y = row.get_combined_minimum_size().y + 16.0
	row.minimum_size_changed.connect(fit)
	fit.call()


func _text(into: Control, text: String, size_: int, colour := UI.PAPER) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", size_)
	l.add_theme_color_override("font_color", colour)
	if into is VBoxContainer and into.get_parent() is HBoxContainer and into.get_parent() != facts: l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	into.add_child(l)
	return l


## One man of a regiment, cut out of the sheet and dyed in its colours.
func _soldier(of: RegimentDef) -> Texture2D:
	var sheet := (load("res://art/sheet.png") as Texture2D).get_image()
	var im := Image.create_empty(20, 20, false, Image.FORMAT_RGBA8)
	for y in 20:
		for x in 20:
			var p := sheet.get_pixel(x, of.sprite_row * 20 + y)
			if p.a < 0.5: continue
			var row := int(p.g * 32.0)
			im.set_pixel(x, y, Ramp.colour(of.cloth if row == Ramp.AMBER else row, mini(7, int(p.r * 8.0) + 1)))
	return ImageTexture.create_from_image(im)


## A gem for a boon, a cross for healing.
func _badge(colour: Color, kind: int) -> Texture2D:
	const SHAPES: Array[Array] = [["....oo....", "...o##o...", "..o####o..", ".o######o.", "o########o", "o########o", ".o######o.", "..o####o..", "...o##o...", "....oo...."], ["...oooo...", "...o##o...", "...o##o...", "oooo##oooo", "o########o", "o########o", "oooo##oooo", "...o##o...", "...o##o...", "...oooo..."]]
	var im := Image.create_empty(20, 14, false, Image.FORMAT_RGBA8)
	for y in 10: for x in 10:
		var c: String = SHAPES[kind][y][x]
		if c != ".": im.set_pixel(x + 5, y + 2, colour.darkened(0.55) if c == "o" else colour.lightened(0.45) if x + y < 8 else colour)
	return ImageTexture.create_from_image(im)


## The foe itself, seen by a camera of its own.
func _portrait(foe: BossDef) -> Control:
	var frame := SubViewportContainer.new()
	frame.custom_minimum_size = Vector2(128, 104)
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
	air.environment.background_color = Color(0.36, 0.17, 0.36)
	view.add_child(air)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 35, 0)
	view.add_child(sun)
	var body := foe.scene.instantiate()
	view.add_child(body)
	var box := AABB()
	for b: Node in body.find_children("*", "MeshInstance3D", true, false):
		if b is StoneBlock:
			var one := _place_of(b, body) * AABB(-b.size * 0.5, b.size)
			box = box.merge(one) if box.has_volume() else one
	var camera := Camera3D.new()
	camera.fov = 30.0
	view.add_child(camera)
	var far := maxf(box.size.y, box.size.x * 0.72)
	camera.look_at_from_position(box.get_center() + Vector3(0.75, 0.55, 2.0) * far, box.get_center(), Vector3.UP)
	return frame


## The frame is not in the tree yet, so nothing knows its global place.
func _place_of(node: Node3D, root: Node) -> Transform3D:
	var at := Transform3D.IDENTITY
	var n: Node = node
	while n != root:
		at = (n as Node3D).transform * at
		n = n.get_parent()
	return at


func _show_army(from: RunState) -> void:
	if from == null: return
	for k in from.troops.size():
		var t := from.troops[k]
		var c: Button = CARD.instantiate()
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.custom_minimum_size.x = minf(150.0, floorf(1205.0 / maxi(8, from.troops.size())) - 5.0)
		army.add_child(c)
		(c.get_node("%Key") as Control).self_modulate = Ramp.colour(t.def.cloth, 5).lightened(0.24)
		(c.get_node("%KeyText") as Label).text = str((k + 1) % 10)
		(c.get_node("%Text") as Label).text = t.def.title
		(c.get_node("%Status") as Label).text = "Veteran %d" % t.experience if t.experience > 0 else "Fresh"
		(c.get_node("%Number") as Label).text = "%d/%d" % [t.men, from.full(t)] if t.men < from.full(t) else str(t.men)
		(c.get_node("%Bar") as SegmentBar).fill = Ramp.colour(t.def.cloth, 5)
		(c.get_node("%Bar") as SegmentBar).share = float(t.men) / from.full(t)
		for bar: String in ["%Spirit", "%Stamina"]: (c.get_node(bar) as Control).hide()
	var seen: Array[BoonDef] = []
	for b in from.boons:
		if b in seen: continue
		seen.append(b)
		var p := PanelContainer.new()
		p.tooltip_text = b.text
		p.add_theme_stylebox_override("panel", UI.box(UI.INK, UI.LINE, 1, 4))
		boons.add_child(p)
		var n := from.boons.count(b)
		_text(p, b.title + (" x%d" % n if n > 1 else ""), 17, UI.GOLD if b in def.relics() else UI.ICE if from.hero and (b == from.hero.gift or b in from.hero.boons) else UI.ALERT)


# ---- save ----

func _save() -> void:
	_saved = null if state == null or state.has_ended() else state
	var file := FileAccess.open(save_path, FileAccess.WRITE)
	if file == null: return push_warning("The climb cannot be saved: %s" % error_string(FileAccess.get_open_error()))
	file.store_string(JSON.stringify({ best = best, wins = wins, wins_by = wins_by, run = _saved.to_dict() if _saved else null }))


func _load() -> void:
	if not FileAccess.file_exists(save_path): return
	var json := JSON.new() # its parse() stays quiet about a damaged file
	if json.parse(FileAccess.get_file_as_string(save_path)) != OK or not json.data is Dictionary: return
	best = int(json.data.get("best", 0))
	wins = int(json.data.get("wins", 0))
	if json.data.get("wins_by") is Dictionary: wins_by = json.data.wins_by
	if json.data.get("run") is Dictionary: _saved = RunState.from_dict(def, json.data.run)
