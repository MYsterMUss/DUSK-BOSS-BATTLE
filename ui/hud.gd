class_name Hud
extends CanvasLayer
## Signs around the battle: health of the boss or of the enemy army, speed, the regiments and what is happening. They stay at the edges,
## so the field is free for orders. The look comes from ui/kit.gd and ui/theme.tres.

const UI := preload("res://ui/kit.gd")
const Blueprint := preload("res://ui/blueprint.gd")

@export var battle: Battle
@export var commander: Commander

@onready var title: Label = %Title
@onready var pips: Label = %Pips
@onready var condition: Label = %Condition
@onready var vital: Label = %Vital
@onready var core_bar: SegmentBar = %CoreBar
@onready var parts: GridContainer = %Parts
@onready var speeds: HBoxContainer = %Speeds
@onready var news: Label = %News
@onready var command: Control = %Command
@onready var hint: Label = %Hint
@onready var cards: HBoxContainer = %Cards
@onready var forms: HBoxContainer = %Forms
@onready var start: Button = %Start
@onready var end: Control = %End

var _signs: Dictionary[Target, Button] = {}
var _cards: Dictionary[Regiment, Button] = {}
var _forms: Dictionary[StringName, Button] = {}
var _powers: Dictionary[PowerDef, Button] = {}
var _news_until := 0
var _message := ""
var _warning := UI.box(Color("391a2bed"), UI.ALERT, 2, 8)
var _notice := UI.box(Color("161425f5"), UI.GOLD, 1, 8)
var blueprint: Blueprint


func _ready() -> void:
	if not battle.is_node_ready(): await battle.ready
	_dress()
	if battle.boss: _present_giant()
	else: _present_army()
	for n in battle.regiments.size():
		var r := battle.regiments[n]
		var b: Button = preload("res://ui/card.tscn").instantiate()
		cards.add_child(b)
		var colour := Ramp.colour(r.def.cloth, 5, battle.def.land)
		(b.get_node("%Key") as Control).self_modulate = colour.lightened(0.24)
		(b.get_node("%KeyText") as Label).text = str((n + 1) % 10)
		(b.get_node("%Text") as Label).text = r.def.title
		(b.get_node("%Bar") as SegmentBar).fill = colour
		(b.get_node("%Stamina") as SegmentBar).fill = Signs.STAMINA
		b.custom_minimum_size.x = minf(140.0, floorf((1270.0 - 5.0 * battle.regiments.size()) / battle.regiments.size()))
		b.tooltip_text = "Key %d" % ((n + 1) % 10)
		b.pressed.connect(func() -> void: commander.select([r], Input.is_key_pressed(KEY_SHIFT)))
		_cards[r] = b
	_make_forms()
	_make_powers()
	(%Pause as Button).pressed.connect(func() -> void: if battle.started and not battle.over: battle.clock.paused = not battle.clock.paused)
	for i in BattleClock.SPEEDS.size():
		var b := speeds.get_child(i + 1) as Button
		b.pressed.connect(func() -> void: if battle.started: battle.clock.set_speed(BattleClock.SPEEDS[i]))
	start.pressed.connect(battle.begin)
	(%Again as Button).pressed.connect(_go_on)
	battle.said.connect(say)
	battle.began.connect(_show_speed)
	battle.ended.connect(_on_ended)
	battle.clock.changed.connect(_show_speed)
	_show_speed()


func _present_giant() -> void:
	var def := battle.def.boss
	title.text = def.title
	pips.text = "◆".repeat(def.pips) + "◇".repeat(3 - def.pips)
	for p in battle.boss.parts:
		if p.def.vital:
			core_bar.notches = p.def.stagger_at
			continue
		_sign(p)


func _present_army() -> void:
	title.text = battle.def.enemy.title
	core_bar.fill = Signs.ENEMY
	if battle.enemies.size() > 5: parts.columns = 4
	for r in battle.enemies: _sign(r)
	(%Blueprint as Button).tooltip_text = "All enemy regiments, their armour and what helps."


## What a scene file cannot take from the kit.
func _dress() -> void:
	UI.primary(start)
	UI.primary(%Again)
	(%PauseSign as Label).add_theme_stylebox_override("normal", UI.box(UI.INK, UI.ICE, 1, 5))
	hint.add_theme_stylebox_override("normal", UI.box(Color("171527ee"), UI.LINE, 1, 9))
	(%Card as Control).add_theme_stylebox_override("panel", UI.box(Color("17142a"), UI.GOLD, 2, 24))
	blueprint = Blueprint.new()
	$Screen.add_child(blueprint)
	blueprint.setup(self)
	(%Blueprint as Button).pressed.connect(toggle_blueprint)


func toggle_blueprint() -> void:
	blueprint.visible = not blueprint.visible and not battle.over


func _unhandled_key_input(event: InputEvent) -> void:
	if not blueprint or not event is InputEventKey or not event.pressed or event.echo: return
	if event.physical_keycode == KEY_I: toggle_blueprint()
	elif event.is_action(&"cancel") and blueprint.visible: blueprint.hide()
	else: return
	get_viewport().set_input_as_handled()


## A small plate with the key that does the same as the button.
func _key_plate(b: Button, key: Key) -> void:
	var plate := UI.label(b, OS.get_keycode_string(key), Rect2(6, 6, 21, 21), 18, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	plate.add_theme_stylebox_override("normal", UI.box(UI.INK, UI.LINE))


## One button for each battle formation that somebody in this army knows.
func _make_forms() -> void:
	for key in Commander.FORMATIONS:
		var id := Commander.FORMATIONS[key]
		var known: Array = battle.regiments.map(func(r: Regiment) -> FormationDef: return r.def.knows(id)).filter(func(f: FormationDef) -> bool: return f != null)
		if known.is_empty(): continue
		var b := Button.new()
		b.text = "     " + known[0].title
		b.custom_minimum_size.y = 33
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		_key_plate(b, key)
		b.tooltip_text = known[0].advice
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 20)
		b.pressed.connect(func() -> void: commander.order_formation(commander.selected, id))
		forms.add_child(b)
		_forms[id] = b


## One button for each command, and above them whoever gives them.
func _make_powers() -> void:
	var hero := battle.def.hero
	(%Hero as Control).visible = hero != null
	if hero:
		(%Face as TextureRect).texture = hero.face_picture()
		(%HeroName as Label).text = hero.title
		(%HeroBar as SegmentBar).fill = Ramp.colour(hero.colour, 5, battle.def.land)
	for k in battle.powers.known.size():
		var p := battle.powers.known[k]
		var b := Button.new()
		b.text = "     " + p.title
		b.custom_minimum_size.y = 33
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		_key_plate(b, Commander.POWERS[k])
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.tooltip_text = p.text
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 20)
		b.pressed.connect(func() -> void: commander.order_power(p))
		(%Powers as Container).add_child(b)
		var cost := Label.new()
		cost.text = str(int(p.cost))
		cost.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		cost.add_theme_font_size_override("font_size", 20)
		cost.add_theme_color_override("font_color", UI.ICE)
		cost.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 5)
		cost.offset_right = -10
		b.add_child(cost)
		_powers[p] = b


func say(text: String, seconds := 4.0) -> void:
	_message = text
	news.text = text
	_news_until = Time.get_ticks_msec() + int(seconds * 1000)


func aim(p: Target) -> void:
	if commander.selected.is_empty(): say("Choose a regiment first.")
	else: commander.order_attack(commander.selected, p)


## A small sign at the top for something that can be attacked. A click on it is the order.
func _sign(what: Target) -> void:
	var b: Button = preload("res://ui/sign.tscn").instantiate()
	parts.add_child(b)
	(b.get_node("%Text") as Label).text = what.title().trim_prefix("Enemy ").capitalize() if what is Regiment else what.title()
	b.tooltip_text = what.advice()
	b.pressed.connect(func() -> void: aim(what))
	_signs[what] = b


func _show_sign(what: Target, number: String, tint: Color) -> void:
	var b := _signs[what]
	(b.get_node("%Bar") as SegmentBar).share = what.share()
	(b.get_node("%Bar") as SegmentBar).fill = tint
	(b.get_node("%Number") as Label).text = number
	(b.get_node("%Number") as Label).add_theme_color_override("font_color", tint)
	(b.get_node("%Text") as Label).add_theme_color_override("font_color", UI.FAINT if what.is_broken() else UI.ICE if battle.pointed == what else UI.PAPER)
	b.disabled = what.is_broken()


func _process(_delta: float) -> void:
	_show_news()
	_show_powers()
	if battle.boss: _show_giant()
	else: _show_army()
	for r in _cards:
		var b := _cards[r]
		(b.get_node("%Bar") as SegmentBar).share = float(r.count()) / r.def.unit_count
		var spirit := b.get_node("%Spirit") as SegmentBar
		spirit.share = r.spirit.leadership / 100.0
		spirit.fill = Signs.COURAGE[r.spirit.courage()]
		(b.get_node("%Stamina") as SegmentBar).share = r.spirit.stamina / 100.0
		(b.get_node("%Number") as Label).text = str(r.count())
		var status := b.get_node("%Status") as Label
		status.text = r.doing() if r.is_alive() else "Gone"
		status.add_theme_color_override("font_color", UI.ICE if r.is_inspired() else UI.ALERT if r.is_blocked or not r.obeys() else UI.FAINT)
		b.set_pressed_no_signal(r.selected)
		b.disabled = not r.obeys()
	forms.visible = not commander.selected.is_empty() and not battle.over
	for id in _forms:
		var able := commander.selected.filter(func(r: Regiment) -> bool: return r.def.knows(id) != null)
		_forms[id].disabled = able.is_empty()
		_forms[id].set_pressed_no_signal(not able.is_empty() and able.all(func(r: Regiment) -> bool: return r.form.id == id))
	hint.visible = not battle.over
	hint.text = _advice()
	blueprint.refresh()


func _show_giant() -> void:
	for p in battle.boss.parts:
		if p.def.vital:
			core_bar.share = p.share()
			core_bar.fill = Color("ff589c") if p.is_open() else Color("ac84ad")
			vital.text = "%d%%" % ceili(p.share() * 100.0)
			condition.add_theme_color_override("font_color", UI.ICE if battle.boss.is_down() else UI.GOLD)
			condition.text = _march_text() if battle.boss.def.marches and not p.is_broken() else "Core broken" if p.is_broken() else battle.boss.plight() if battle.boss.plight() else "Down" if battle.boss.is_down() else "Core open" if p.is_open() else "Core covered"
			continue
		_show_sign(p, "broken" if p.is_broken() else "%d%%" % ceili(p.share() * 100.0), UI.FAINT if p.is_broken() else UI.ALERT if p.condition == BossPart.Condition.CRACKED else UI.GOLD)


## Only men who still obey count: the rest is on its way off the field.
func _show_army() -> void:
	var stand := 0
	var all := 0
	for r in battle.enemies:
		all += r.def.unit_count
		if r.obeys(): stand += r.count()
		_show_sign(r, "%d%%" % ceili(r.share() * 100.0) if r.obeys() else "running" if r.is_alive() else "gone", UI.GOLD if r.obeys() else UI.FAINT)
	core_bar.share = float(stand) / maxi(1, all)
	vital.text = "%d%%" % ceili(core_bar.share * 100.0)
	condition.text = "%d of %d stand" % [_standing(), battle.enemies.size()]


func _standing() -> int:
	return battle.enemies.filter(func(r: Regiment) -> bool: return r.obeys()).size()


## While a blow is on its way, the seconds that are left come before everything else.
func _show_news() -> void:
	var boss := battle.boss
	var danger := boss != null and battle.fighting() and boss.state == Boss.State.WINDUP and boss.attack != null and not boss.attack.warning.is_empty()
	(%NewsBox as Control).visible = danger or Time.get_ticks_msec() < _news_until
	news.text = "%.1fs   /   %s" % [maxf(0.0, boss.attack.windup - boss.state_time), boss.attack.warning] if danger else _message
	(%NewsBox as Control).add_theme_stylebox_override("panel", _warning if danger else _notice)
	news.add_theme_color_override("font_color", UI.ALERT if danger else UI.PAPER)


func _go_on() -> void:
	if battle.left.has_connections(): battle.left.emit()
	else: get_tree().reload_current_scene()


func _show_powers() -> void:
	var powers := battle.powers
	command.visible = not battle.over and not powers.known.is_empty()
	(%Resolve as Label).text = str(int(powers.resolve)) if powers.bearer() else "no leader" if battle.def.hero else "no standard"
	if battle.def.hero: _show_hero()
	(%ResolveBar as SegmentBar).share = powers.resolve / Powers.MOST
	for p in _powers: _powers[p].disabled = not powers.can(p, commander.selected)


func _show_hero() -> void:
	for r in battle.regiments:
		if r.def.leader_health <= 0.0: continue
		var left := maxf(0.0, r.soldiers.hp[0]) / r.def.leader_health
		(%HeroBar as SegmentBar).share = left
		(%HeroState as Label).text = "Fallen" if left <= 0.0 else "The guard runs" if not r.obeys() and r.is_alive() else "Leads %d" % maxi(0, r.count() - 1) if r.is_alive() else "Gone"
		(%Face as TextureRect).modulate = Color.WHITE if left > 0.0 and r.obeys() else Color("6b5f7c")


func _advice() -> String:
	if battle.pointed and not battle.over: return battle.pointed.advice()
	if commander.selected.is_empty(): return "Click a regiment, or drag a box around several."
	if commander.selected.size() == 1 and battle.started:
		var r := commander.selected[0]
		var state := "%s: %s, %s. %s" % [r.def.title, Spirit.COURAGE[r.spirit.courage()], Spirit.FATIGUE[r.spirit.fatigue()].to_lower(), r.form.title]
		return state + (", braced" if r.is_braced() else ", friends in the line of fire" if r.is_blocked else "")
	return "Right-drag draws the front line. " + ("Click a ring on the boss to attack that part." if battle.boss else "Click a red ring to attack that regiment.")


## How far it still has to go is what counts against a boss that marches.
func _march_text() -> String:
	var far := maxf(0.0, battle.boss.flat.distance_to(battle.def.camp) - battle.boss.def.keep_distance)
	return "%s%d m to your camp" % [battle.boss.plight() + ", " if battle.boss.plight() else "Down, " if battle.boss.is_down() else "Pinned, " if battle.boss.is_pinned else "", roundi(far)]


func _show_speed() -> void:
	var clock := battle.clock
	start.visible = not battle.started
	speeds.visible = battle.fighting()
	(%Pause as Button).text = "Resume" if clock.paused else "Pause"
	(%Pause as Button).set_pressed_no_signal(clock.paused)
	for i in BattleClock.SPEEDS.size(): (speeds.get_child(i + 1) as Button).set_pressed_no_signal(not clock.paused and is_equal_approx(clock.speed, BattleClock.SPEEDS[i]))
	(%PauseSign as Control).visible = clock.paused and battle.started and not battle.over


func _on_ended(won: bool) -> void:
	_show_speed()
	blueprint.hide()
	await get_tree().create_timer(3.0, true, false, true).timeout
	_show_end(won)


func _show_end(won: bool) -> void:
	if battle.left.has_connections(): (%Again as Button).text = "Go on"
	var beaten := "%s has fallen" % battle.def.boss.title if battle.boss else "%s is beaten" % battle.def.enemy.title
	var left := "%d percent of the core was left." % roundi(battle.boss.part(&"CORE").share() * 100.0) if battle.boss else "%d of %d enemy regiments still stood." % [_standing(), battle.enemies.size()]
	(%Result as Label).text = beaten if won else battle.why if battle.why else "The army is broken"
	(%Tally as Label).text = "%d soldiers walk home. It took %d:%02d." % [battle.soldiers_left(), int(battle.clock.now) / 60, int(battle.clock.now) % 60] if won else left
	end.show()
