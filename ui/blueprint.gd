extends VBoxContainer
## Keep the information in one row per part so every target stays visible.

const UI := preload("res://ui/kit.gd")
const WIDTH := 648
var _hud: Hud
var _stats: Array[Label] = []
var _rows: Array[Button] = []


func setup(hud: Hud) -> void:
	_hud = hud
	set_anchors_preset(PRESET_CENTER)
	grow_vertical = GROW_DIRECTION_BOTH
	custom_minimum_size.x = WIDTH
	add_theme_constant_override("separation", 2)
	position = Vector2(-WIDTH / 2, 0) + get_parent_area_size() / 2
	var header := Panel.new()
	add_child(header)
	header.add_theme_stylebox_override("panel", UI.box(UI.INK, UI.GOLD))
	header.custom_minimum_size.y = 48
	UI.label(header, hud.battle.def.boss.title + "   /   Blueprint", Rect2(15,3,465,42), 28, UI.GOLD)
	var close := Button.new()
	close.text = "Close   [Tab]"
	close.focus_mode = FOCUS_NONE
	close.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	close.add_theme_font_size_override("font_size", 19)
	close.position = Vector2(508,6)
	close.size = Vector2(132,36)
	header.add_child(close)
	close.pressed.connect(hide)
	for p in hud.battle.boss.parts:
		var row := Button.new()
		row.custom_minimum_size.y = 66
		row.focus_mode = FOCUS_NONE
		row.tooltip_text = p.def.advice
		add_child(row)
		UI.label(row, p.def.title, Rect2(15,1,183,32), 24, UI.PAPER)
		_stats.append(UI.label(row, "", Rect2(195,1,438,32), 20, UI.ICE, HORIZONTAL_ALIGNMENT_RIGHT))
		UI.paragraph(row, p.def.advice, Rect2(15,27,618,35), 18, UI.FAINT)
		row.pressed.connect(_target.bind(p))
		_rows.append(row)
	var footer := UI.label(self, "Select troops, then click an exposed part to attack.", Rect2(), 21, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	footer.add_theme_stylebox_override("normal", UI.box(UI.INK, UI.LINE, 1, 10))
	visibility_changed.connect(refresh)
	hide()


func _target(p: BossPart) -> void:
	_hud.aim(p)
	hide()


func refresh() -> void:
	if not visible: return
	for i in _rows.size():
		var p := _hud.battle.boss.parts[i]
		var cracked := p.condition == BossPart.Condition.CRACKED
		var armor := p.def.armor * (p.def.cracked_armor if cracked else 1.0)
		if _hud.battle.hero.hardened: armor = minf(95, armor * 1.25)
		var state := "Broken" if p.is_broken() else "Guarded" if not p.is_open() else "Cracked" if cracked else "Exposed"
		_rows[i].disabled = not p.is_open()
		_rows[i].mouse_default_cursor_shape = CURSOR_POINTING_HAND if p.is_open() else CURSOR_ARROW
		_stats[i].text = "%s    /    %d%% HP    /    %d armour vs flat fire" % [state,ceili(100*p.share()),armor]
		_stats[i].add_theme_color_override("font_color", UI.ICE if p.is_open() else UI.FAINT)
