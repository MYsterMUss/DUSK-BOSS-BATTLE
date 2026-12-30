class_name Hud
extends CanvasLayer
## Signs around the battle: health of the boss, speed, the regiments and what is happening.

@export var battle: Battle
@export var commander: Commander

@onready var title: Label = %Title
@onready var pips: Label = %Pips
@onready var condition: Label = %Condition
@onready var core_bar: SegmentBar = %CoreBar
@onready var parts: HBoxContainer = %Parts
@onready var speeds: HBoxContainer = %Speeds
@onready var news: Label = %News
@onready var command: Control = %Command
@onready var hint: Label = %Hint
@onready var cards: HBoxContainer = %Cards
@onready var forms: HBoxContainer = %Forms
@onready var start: Button = %Start
@onready var end: Control = %End

var _part_signs: Dictionary[BossPart, Button] = {}
var _cards: Dictionary[Regiment, Button] = {}
var _forms: Dictionary[StringName, Button] = {}
var _powers: Dictionary[PowerDef, Button] = {}
var _news_until := 0


func _ready() -> void:
	if not battle.is_node_ready(): await battle.ready
	var def := battle.def.boss
	title.text = def.title
	pips.text = "◆".repeat(def.pips) + "◇".repeat(3 - def.pips)
	for p in battle.boss.parts:
		if p.def.vital:
			core_bar.notches = p.def.stagger_at
			continue
		var b := _sign(parts, p.def.title, Color(1.0, 0.72, 0.2))
		b.tooltip_text = p.def.advice
		b.pressed.connect(func() -> void: _aim(p))
		_part_signs[p] = b
	for n in battle.regiments.size():
		var r := battle.regiments[n]
		var b: Button = preload("res://ui/card.tscn").instantiate()
		cards.add_child(b)
		var colour := Ramp.colour(r.def.cloth, 5, battle.def.land)
		(b.get_node("%Key") as Control).self_modulate = colour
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
	battle.began.connect(func() -> void: start.hide())
	battle.ended.connect(_on_ended)
	battle.clock.changed.connect(_show_speed)
	_show_speed()


## One button for each battle formation that somebody in this army knows.
func _make_forms() -> void:
	for key in Commander.FORMATIONS:
		var id := Commander.FORMATIONS[key]
		var known: Array = battle.regiments.map(func(r: Regiment) -> FormationDef: return r.def.knows(id)).filter(func(f: FormationDef) -> bool: return f != null)
		if known.is_empty(): continue
		var b := Button.new()
		b.text = "%s  %s" % [OS.get_keycode_string(key), known[0].title]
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
		b.text = "%s   %s" % [OS.get_keycode_string(Commander.POWERS[k]), p.title]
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
		cost.add_theme_color_override("font_color", Color(0.45, 0.9, 0.86))
		cost.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 5)
		cost.offset_right = -10
		b.add_child(cost)
		_powers[p] = b


func say(text: String, seconds := 4.0) -> void:
	news.text = text
	_news_until = Time.get_ticks_msec() + int(seconds * 1000)


func _aim(p: BossPart) -> void:
	if commander.selected.is_empty(): say("Choose a regiment first.")
	else: commander.order_attack(commander.selected, p)


func _sign(into: Container, text: String, colour: Color) -> Button:
	var b: Button = preload("res://ui/sign.tscn").instantiate()
	into.add_child(b)
	(b.get_node("%Text") as Label).text = text
	(b.get_node("%Bar") as SegmentBar).fill = colour
	return b


func _process(_delta: float) -> void:
	(%NewsBox as Control).visible = Time.get_ticks_msec() < _news_until
	_show_powers()
	for p in battle.boss.parts:
		if p.def.vital:
			core_bar.share = p.share()
			core_bar.fill = Color(1.0, 0.36, 0.66) if p.is_open() else Color(0.52, 0.42, 0.50)
			condition.text = _march_text() if battle.boss.def.marches and not p.is_broken() else "Core broken" if p.is_broken() else battle.boss.plight() if battle.boss.plight() else "Down" if battle.boss.is_down() else "Core open" if p.is_open() else "Core covered"
			continue
		var b := _part_signs[p]
		(b.get_node("%Bar") as SegmentBar).share = p.share()
		(b.get_node("%Number") as Label).text = "broken" if p.is_broken() else "%d%%" % ceili(p.share() * 100.0)
		(b.get_node("%Bar") as SegmentBar).fill = Color(1.0, 0.5, 0.22) if p.condition == BossPart.Condition.CRACKED else Color(1.0, 0.72, 0.2)
		b.disabled = p.is_broken()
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
		status.add_theme_color_override("font_color", Color(0.37, 0.9, 0.88) if r.is_inspired() else Color(1.0, 0.45, 0.4) if r.is_blocked or not r.obeys() else Color(0.68, 0.6, 0.72))
		b.set_pressed_no_signal(r.selected)
		b.disabled = not r.obeys()
	forms.visible = not commander.selected.is_empty() and not battle.over
	for id in _forms:
		var able := commander.selected.filter(func(r: Regiment) -> bool: return r.def.knows(id) != null)
		_forms[id].disabled = able.is_empty()
		_forms[id].set_pressed_no_signal(not able.is_empty() and able.all(func(r: Regiment) -> bool: return r.form.id == id))
	hint.text = _advice()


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
		(%Face as TextureRect).modulate = Color.WHITE if left > 0.0 and r.obeys() else Color(0.42, 0.36, 0.48)


func _advice() -> String:
	if battle.pointed_part and not battle.over: return battle.pointed_part.def.advice
	if commander.selected.is_empty(): return "Click a regiment, or drag a box around several."
	if commander.selected.size() == 1 and battle.started:
		var r := commander.selected[0]
		var state := "%s: %s, %s. %s" % [r.def.title, Spirit.COURAGE[r.spirit.courage()], Spirit.FATIGUE[r.spirit.fatigue()].to_lower(), r.form.title]
		return state + (", braced" if r.is_braced() else ", friends in the line of fire" if r.is_blocked else "")
	return "Right-drag draws the front line. Click a ring on the boss to attack that part."


## How far it still has to go is what counts against a boss that marches.
func _march_text() -> String:
	var far := maxf(0.0, battle.boss.flat.distance_to(battle.def.camp) - battle.boss.def.keep_distance)
	return "%s%d m to your camp" % [battle.boss.plight() + ", " if battle.boss.plight() else "Down, " if battle.boss.is_down() else "Pinned, " if battle.boss.is_pinned else "", roundi(far)]


func _show_speed() -> void:
	var clock := battle.clock
	(%Pause as Button).set_pressed_no_signal(clock.paused)
	for i in BattleClock.SPEEDS.size(): (speeds.get_child(i + 1) as Button).set_pressed_no_signal(not clock.paused and is_equal_approx(clock.speed, BattleClock.SPEEDS[i]))
	(%PauseSign as Control).visible = clock.paused and battle.started and not battle.over


func _on_ended(won: bool) -> void:
	await get_tree().create_timer(3.0, true, false, true).timeout
	if battle.left.has_connections(): (%Again as Button).text = "Go on"
	(%Result as Label).text = "%s has fallen" % battle.def.boss.title if won else battle.why if battle.why else "The army is broken"
	(%Tally as Label).text = "%d soldiers walk home. It took %d:%02d." % [battle.soldiers_left(), int(battle.clock.now) / 60, int(battle.clock.now) % 60] if won else "%d percent of the core was left." % roundi(battle.boss.part(&"CORE").share() * 100.0)
	end.show()
