extends Button
## A part target or a regiment selector. Regiment colours match the banners on the field.

const UI := preload("res://ui/kit.gd")
@onready var title: Label = %Text
@onready var number: Label = %Number
@onready var bar: SegmentBar = %Bar
var _status: Label
var _emblem: Label
var _regiment: Regiment


func setup_part(part: BossPart) -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.text = part.def.title
	tooltip_text = part.def.advice
	toggle_mode = false
	bar.fill = UI.GOLD
	number.add_theme_font_size_override("font_size", 18)
	number.add_theme_color_override("font_color", UI.GOLD)


func update_part(part: BossPart, aimed: bool) -> void:
	disabled = part.is_broken()
	bar.share = part.share()
	var cracked := part.condition == BossPart.Condition.CRACKED
	number.text = "Broken" if disabled else "%d%%" % ceili(part.share() * 100)
	var tint := UI.FAINT if disabled else UI.ALERT if cracked else UI.GOLD
	bar.fill = tint
	number.add_theme_color_override("font_color", tint)
	title.add_theme_color_override("font_color", UI.FAINT if disabled else UI.ICE if aimed else UI.PAPER)
	if cracked and not disabled: tooltip_text = "Cracked armour. " + part.def.advice


func setup_regiment(r: Regiment, slot: int, b: Battle) -> void:
	_regiment = r
	custom_minimum_size.y = 69
	title.text = r.def.title.get_slice(" ", 0).get_slice("-", 0) if b.hero else r.def.title
	var colour := Ramp.colour(r.def.cloth, 5, b.def.land)
	bar.fill = colour
	tooltip_text = "%s   /   Key %d   /   Shift-click to add or remove" % [r.def.title, slot]
	_emblem = UI.label(self, str(slot), Rect2(10,27,20,20), 18, UI.INK, HORIZONTAL_ALIGNMENT_CENTER)
	_emblem.add_theme_stylebox_override("normal", UI.box(colour.lightened(0.24)))
	_status = UI.label(self, "", Rect2(36,25,90,24), 18, UI.FAINT)


func update_regiment() -> void:
	var r := _regiment
	var alive := r.count()
	bar.share = float(alive) / r.def.unit_count
	number.text = str(alive)
	set_pressed_no_signal(r.selected)
	disabled = not r.is_alive()
	var state := "Holding" if r.battle.started else "Ready"
	if r.order == Regiment.Order.MOVE: state = "Moving"
	if r.order == Regiment.Order.ATTACK and r.target: state = r.target.def.title
	if r.braced: state = "Braced"
	if r.fatigue >= 66: state = "Exhausted"
	if disabled: state = "Lost"
	_status.text = state
	_status.add_theme_color_override("font_color", UI.ALERT if disabled or r.fatigue >= 66 else UI.ICE if r.selected or r.braced else UI.FAINT)
	number.add_theme_color_override("font_color", UI.ICE if r.selected else UI.PAPER)
	_emblem.modulate = Color.WHITE if not disabled else Color("96889a")
	modulate = Color.WHITE if not disabled else Color("c4bcd3")
