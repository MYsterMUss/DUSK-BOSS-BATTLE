extends VBoxContainer
## Live hero resources, ability buttons and their keyboard equivalents.

const UI := preload("res://ui/kit.gd")
const WIDTH := 290
var _focus: Label
var _poise: Label
var _gauge: SegmentBar
var _skills: Array[Button] = []
var _costs: Array[Label] = []
var _cooldowns: Array[ColorRect] = []
var _hud: Hud


func setup(hud: Hud) -> void:
	_hud = hud
	position = Vector2(12,12)
	custom_minimum_size.x = WIDTH
	add_theme_constant_override("separation", 2)
	var header := Panel.new()
	add_child(header)
	header.custom_minimum_size.y = 50
	header.add_theme_stylebox_override("panel", UI.box(Color("161429fa"), UI.LINE))
	header.tooltip_text = "Ranged units near the rear station reload 10% faster. Brace spears to build Poise and stagger the titan."
	UI.label(header, "Vaelor", Rect2(10,1,96,32), 28, UI.GOLD)
	_focus = UI.label(header, "", Rect2(90,3,95,30), 19, UI.ICE, HORIZONTAL_ALIGNMENT_RIGHT)
	_poise = UI.label(header, "", Rect2(185,3,95,30), 19, UI.PAPER, HORIZONTAL_ALIGNMENT_RIGHT)
	_gauge = SegmentBar.new()
	header.add_child(_gauge)
	_gauge.mouse_filter = MOUSE_FILTER_IGNORE
	_gauge.position = Vector2(9,33)
	_gauge.size = Vector2(272,10)
	_gauge.fill = UI.ICE
	_gauge.segments = 10
	for i in Vaelor.HERO.abilities.size():
		var ability := Vaelor.HERO.abilities[i]
		var b := _button(self, "", _choose.bind(i))
		b.tooltip_text = ability.effect
		b.toggle_mode = true
		var key := UI.label(b, "ZXCV"[i], Rect2(7,5,23,22), 19, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
		key.add_theme_stylebox_override("normal", UI.box(UI.INK, UI.LINE))
		UI.label(b, ability.title, Rect2(38,1,188,30), 20)
		_costs.append(UI.label(b, "", Rect2(222,1,57,30), 19, UI.ICE, HORIZONTAL_ALIGNMENT_RIGHT))
		var line := ColorRect.new()
		line.color = UI.GOLD
		line.mouse_filter = MOUSE_FILTER_IGNORE
		line.position = Vector2(2,29)
		b.add_child(line)
		_cooldowns.append(line)
		_skills.append(b)
	var actions := HBoxContainer.new()
	add_child(actions)
	actions.add_theme_constant_override("separation", 2)
	_button(actions, "[F]  Brace", hud.commander.brace_spears).tooltip_text = "Brace or release selected spears."
	_button(actions, "[Tab]  Blueprint", hud.toggle_blueprint).tooltip_text = "Inspect armour and choose a target."


func _button(parent: Container, value: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = value
	b.focus_mode = FOCUS_NONE
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size", 20)
	b.custom_minimum_size.y = 32
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	b.pressed.connect(action)
	parent.add_child(b)
	return b


func _choose(i: int) -> void:
	var b := _hud.battle
	if not b.fighting():
		_hud.say("Start the battle to use abilities.", 2)
		return
	if b.clock.now < b.hero.ready_at[i] or b.hero.focus < Vaelor.HERO.abilities[i].focus:
		_hud.say("Waiting for Focus or cooldown.", 2)
		return
	_hud.blueprint.hide()
	_hud.commander.aiming_skill = -1 if _hud.commander.aiming_skill == i else i


func refresh() -> void:
	var b := _hud.battle
	var h := b.hero
	var now := b.clock.now
	_focus.text = "%d Focus" % h.focus
	_poise.text = "%d%% Poise" % h.posture
	_gauge.share = h.focus / 100.0
	for i in _skills.size():
		var skill := Vaelor.HERO.abilities[i]
		var left := h.ready_at[i] - now
		var active := h.dome_until - now if i == 1 else h.mark_until - now if i == 0 else 0.0
		var tint := UI.GOLD if left > 0 else UI.ALERT if h.focus < skill.focus else UI.ICE
		_costs[i].text = "%ds" % ceili(left) if left > 0 else str(skill.focus)
		if active > 0:
			_costs[i].text = "%.1fs up" % active
			tint = UI.ICE
		_costs[i].add_theme_color_override("font_color", tint)
		_skills[i].set_pressed_no_signal(_hud.commander.aiming_skill == i)
		_cooldowns[i].visible = left > 0
		if left > 0: _cooldowns[i].size = Vector2((WIDTH - 4) * left / skill.cooldown, 2)
