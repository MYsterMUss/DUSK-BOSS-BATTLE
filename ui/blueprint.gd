extends VBoxContainer
## All parts of the giant or all regiments of the enemy army at a glance: how whole they are, how thick, and what helps.
## A click on an open one is an order to attack it.

const UI := preload("res://ui/kit.gd")
const WIDTH := 648

var _hud: Hud
var _stats: Array[Label] = []
var _rows: Array[Button] = []


func setup(hud: Hud) -> void:
	_hud = hud
	custom_minimum_size.x = WIDTH
	add_theme_constant_override("separation", 2)
	set_anchors_and_offsets_preset(PRESET_CENTER)
	grow_horizontal = GROW_DIRECTION_BOTH
	grow_vertical = GROW_DIRECTION_BOTH
	var header := Panel.new()
	add_child(header)
	header.add_theme_stylebox_override("panel", UI.box(UI.INK, UI.GOLD))
	header.custom_minimum_size.y = 48
	UI.label(header, hud.battle.def.boss.title + "   /   Blueprint" if hud.battle.boss else hud.battle.def.enemy.title + "   /   Enemy army", Rect2(15, 3, 480, 42), 28, UI.GOLD)
	var close := UI.button(header, "Close   [I]", Rect2(508, 6, 132, 36), hide)
	close.focus_mode = FOCUS_NONE
	close.add_theme_font_size_override("font_size", 19)
	for p in hud.battle.targets():
		var row := Button.new()
		row.custom_minimum_size.y = 66
		row.focus_mode = FOCUS_NONE
		add_child(row)
		UI.label(row, p.title(), Rect2(15, 1, 183, 32), 24)
		_stats.append(UI.label(row, "", Rect2(195, 1, 438, 32), 20, UI.ICE, HORIZONTAL_ALIGNMENT_RIGHT))
		UI.paragraph(row, p.advice(), Rect2(15, 29, 618, 33), 18, UI.FAINT)
		row.pressed.connect(_target.bind(p))
		_rows.append(row)
	var footer := UI.label(self, "Choose regiments, then click an open part to attack it." if hud.battle.boss else "Choose regiments, then click an enemy regiment to attack it.", Rect2(), 21, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	footer.add_theme_stylebox_override("normal", UI.box(UI.INK, UI.LINE, 1, 10))
	hide()


func _target(p: Target) -> void:
	_hud.aim(p)
	hide()


func refresh() -> void:
	if not visible: return
	var all := _hud.battle.targets()
	for i in _rows.size():
		var p := all[i]
		_rows[i].disabled = not p.is_open()
		_rows[i].mouse_default_cursor_shape = CURSOR_POINTING_HAND if p.is_open() else CURSOR_ARROW
		_stats[i].text = _men(p) if p is Regiment else _stone(p)
		_stats[i].add_theme_color_override("font_color", UI.ICE if p.is_open() else UI.FAINT)


func _stone(p: BossPart) -> String:
	var cracked := p.condition == BossPart.Condition.CRACKED
	var armor := p.def.armor * (p.def.cracked_armor if cracked else 1.0)
	var state := "Broken" if p.is_broken() else "Covered" if not p.is_open() else "Cracked" if cracked else "Open"
	return state if p.is_broken() else "%s   /   %d%% health   /   %d armour" % [state, ceili(100.0 * p.share()), roundi(armor)]


func _men(r: Regiment) -> String:
	return "%d men   /   %s   /   %d armour" % [r.count(), Spirit.COURAGE[r.spirit.courage()], roundi(r.def.armor)] if r.is_alive() else "Gone"
