class_name Hud
extends CanvasLayer
## Combat information stays at the edges, leaving the field available for orders.

signal map_requested
signal retry_requested

const UI := preload("res://ui/kit.gd")
const Sign := preload("res://ui/sign.gd")
const Dock := preload("res://ui/command_dock.gd")
const Blueprint := preload("res://ui/blueprint.gd")
const TILE := preload("res://ui/sign.tscn")
const TARGET_HELP := [
	"Click an exposed part to mark it.",
	"Click the ground to place a dome.",
	"Click near allies while the titan is down.",
	"Click an exposed plate below 40% HP."
]

@export var battle: Battle
@export var commander: Commander

@onready var title: Label = %Title
@onready var pips: Label = %Pips
@onready var condition: Label = %Condition
@onready var vital: Label = %Vital
@onready var core_bar: SegmentBar = %CoreBar
@onready var parts: HBoxContainer = %Parts
@onready var speeds: HBoxContainer = %Speeds
@onready var news: Label = %News
@onready var hint: Label = %Hint
@onready var cards: HBoxContainer = %Cards
@onready var start: Button = %Start
@onready var end: Control = %End

var _part_signs: Dictionary[BossPart, Sign] = {}
var _cards: Dictionary[Regiment, Sign] = {}
var blueprint: Blueprint
var dock: Dock
var _group := false
var _news_until := 0
var _message := ""
var _warning := UI.box(Color("391a2bed"), UI.ALERT, 2, 8)
var _notice := UI.box(Color("161425f5"), UI.GOLD, 1, 8)


func _ready() -> void:
	if not battle.is_node_ready(): await battle.ready
	var top: VBoxContainer = $Screen/Top
	var backing := UI.box(Color("141323f5"), UI.LINE)
	top.draw.connect(func() -> void:
		top.draw_style_box(backing, Rect2(Vector2.ZERO,top.size).grow(8)))
	var plate := UI.box(Color("171527ee"), UI.LINE, 1, 9)
	hint.add_theme_stylebox_override("normal", plate)
	%PauseSign.add_theme_stylebox_override("normal", UI.box(UI.INK, UI.ICE, 1, 5))
	%PauseSign.add_theme_color_override("font_color", UI.ICE)
	UI.primary(start)
	UI.primary(%Again)
	start.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if battle.hero:
		dock = Dock.new()
		$Screen.add_child(dock)
		dock.setup(self)
		blueprint = Blueprint.new()
		$Screen.add_child(blueprint)
		blueprint.setup(self)
	var def := battle.def.boss
	_group = def.id == &"sentries"
	title.text = def.title
	if battle.floor_number > 0:
		title.text = ("Final   /   " if battle.floor_number == Ascent.SUMMIT else "F%d   /   " % battle.floor_number) + def.title
	title.add_theme_color_override("font_color", UI.PAPER)
	pips.text = "◆".repeat(def.pips) + "◇".repeat(3 - def.pips)
	for p in battle.boss.parts:
		if p.def.vital and not _group:
			core_bar.notches = p.def.stagger_at
			continue
		var b: Sign = TILE.instantiate()
		parts.add_child(b)
		b.setup_part(p)
		b.pressed.connect(aim.bind(p))
		_part_signs[p] = b
	for n in battle.regiments.size():
		var r := battle.regiments[n]
		var b: Sign = TILE.instantiate()
		cards.add_child(b)
		b.setup_regiment(r, n + 1, battle)
		b.pressed.connect(func() -> void: commander.select([r], Input.is_key_pressed(KEY_SHIFT)))
		_cards[r] = b
	for button in speeds.get_children(): button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	(%Pause as Button).pressed.connect(func() -> void: if battle.fighting(): battle.clock.paused = not battle.clock.paused)
	for i in BattleClock.SPEEDS.size():
		var b := speeds.get_child(i + 1) as Button
		b.pressed.connect(func() -> void: if battle.fighting(): battle.clock.set_speed(BattleClock.SPEEDS[i]))
	start.pressed.connect(battle.begin)
	(%Again as Button).pressed.connect(_retry)
	%Back.pressed.connect(_back)
	battle.said.connect(say)
	battle.began.connect(_show_speed)
	battle.ended.connect(_on_ended)
	battle.clock.changed.connect(_show_speed)
	_show_speed()


func _back() -> void:
	if map_requested.get_connections().is_empty(): get_tree().change_scene_to_file("res://campaign/spire.tscn")
	else: map_requested.emit()


func _retry() -> void:
	if retry_requested.get_connections().is_empty(): get_tree().reload_current_scene()
	else: retry_requested.emit()


func toggle_blueprint() -> void:
	commander.aiming_skill = -1
	blueprint.visible = not blueprint.visible


func say(text: String, seconds := 4.0) -> void:
	_message = text
	_news_until = Time.get_ticks_msec() + int(seconds * 1000)


func aim(p: BossPart) -> void:
	if commander.aiming_skill in [0,3]:
		battle.hero.cast(commander.aiming_skill, battle, p.foot(0), p)
		commander.aiming_skill = -1
	elif commander.selected.is_empty(): say("Choose a regiment first.")
	else: commander.order_attack(commander.selected, p)


func _process(_delta: float) -> void:
	var boss := battle.boss
	_update_notice(boss)
	for p in boss.parts:
		if p.def.vital and not _group:
			core_bar.share = p.share()
			core_bar.fill = Color("ff589c") if p.is_open() else Color("ac84ad")
			vital.text = "%s   %d%%" % [p.def.title, ceili(100 * p.share())]
			condition.text = "Core broken" if p.is_broken() else "Core open" if p.is_open() else "Core covered"
			if boss.is_down(): condition.text = "Down %.1fs" % (boss.def.stagger_seconds - boss.state_time)
			elif not battle.over and not boss.phase_label().is_empty(): condition.text = boss.phase_label()
			condition.add_theme_color_override("font_color", UI.ICE if boss.is_down() else UI.GOLD)
		else:
			_part_signs[p].update_part(p, battle.pointed_part == p)
	if _group:
		var remaining := 0
		var total := 0.0
		for p in boss.parts:
			if not p.is_broken(): remaining += 1
			total += p.share()
		core_bar.share = total / boss.parts.size()
		vital.text = "%d / %d sentries" % [remaining,boss.parts.size()]
		condition.text = "Staggered" if boss.is_down() else ""
	for card in _cards.values(): card.update_regiment()
	if battle.hero:
		dock.refresh()
		blueprint.refresh()
	hint.visible = not battle.over
	hint.text = _advice()
	hint.size.y = hint.get_combined_minimum_size().y
	%Back.offset_top = hint.offset_bottom + 6 if hint.visible else 12
	%Back.offset_bottom = %Back.offset_top + 36


func _update_notice(boss: Boss) -> void:
	var danger := battle.fighting() and boss.state == Boss.State.WINDUP
	news.visible = danger or Time.get_ticks_msec() < _news_until
	if not news.visible: return
	news.add_theme_stylebox_override("normal", _warning if danger else _notice)
	news.add_theme_color_override("font_color", UI.ALERT if danger else UI.PAPER)
	if not danger:
		news.text = _message
		return
	var attack := boss.attack
	var message := attack.warning
	if message.is_empty():
		message = "Clear the marked lane!" if attack.shape == BossAttackDef.Shape.LANE else "Move out of the ring!"
	news.text = "%.1fs   /   %s" % [maxf(0, attack.windup - boss.state_time), message]


func _advice() -> String:
	if commander.aiming_skill >= 0:
		return TARGET_HELP[commander.aiming_skill] + "\nRight-click to cancel."
	if battle.pointed_part: return battle.pointed_part.def.advice
	if commander.selected.is_empty():
		if battle.def.boss.tactics: return battle.def.boss.tactics
		return "Click a regiment or drag a box around several. Break the chest to expose the core."
	return "%d selected   /   Click a ring to attack. Right-drag to form a line." % commander.selected.size()


func _show_speed() -> void:
	var clock := battle.clock
	start.visible = not battle.started
	speeds.visible = battle.fighting()
	%Back.visible = not battle.started or (not battle.hero and (clock.paused or battle.over))
	(%Pause as Button).set_pressed_no_signal(clock.paused)
	(%Pause as Button).text = "Resume" if clock.paused else "Pause"
	for i in BattleClock.SPEEDS.size():
		var active := not clock.paused and is_equal_approx(clock.speed, BattleClock.SPEEDS[i])
		(speeds.get_child(i + 1) as Button).set_pressed_no_signal(active)
	%PauseSign.visible = clock.paused and battle.fighting()
	hint.offset_top = 104 if %PauseSign.visible else 66


func _on_ended(won: bool) -> void:
	_show_speed()
	commander.aiming_skill = -1
	if blueprint: blueprint.hide()
	if battle.hero: return
	await get_tree().create_timer(3.0, true, false, true).timeout
	(%Result as Label).text = "%s has fallen" % battle.def.boss.title if won else "The army is gone"
	(%Tally as Label).text = "%d soldiers walk home. It took %d:%02d." % [battle.soldiers_left(), int(battle.clock.now) / 60, int(battle.clock.now) % 60] if won else "%d percent of the core was left." % roundi(battle.boss.part(&"CORE").share() * 100.0)
	end.show()
