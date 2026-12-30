extends RefCounted
## Shared colours and small controls for the campaign and the battlefield.

const INK := Color("11101f")
const PANEL := Color("211e35")
const LINE := Color("514863")
const GOLD := Color("ffcf7b")
const PAPER := Color("fff3d9")
const ICE := Color("81ece6")
const FAINT := Color("bab6d4")
const ALERT := Color("ff8c91")


static func box(fill: Color, edge := Color.TRANSPARENT, thickness := 1, inset := 0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(thickness)
	style.set_content_margin_all(inset)
	style.anti_aliasing = false
	return style


static func label(parent: Control, value: String, rect: Rect2, pixels: int, tint := PAPER, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var line := Label.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.text = value
	line.add_theme_font_size_override("font_size", pixels)
	line.add_theme_color_override("font_color", tint)
	line.add_theme_constant_override("outline_size", 0)
	line.horizontal_alignment = align
	line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parent.add_child(line)
	line.position = rect.position
	line.size = rect.size
	return line


static func paragraph(parent: Control, value: String, rect: Rect2, pixels: int, tint := PAPER) -> Label:
	var line := label(parent, "", rect, pixels, tint)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.text = value
	return line


static func primary(b: Button) -> void:
	b.add_theme_stylebox_override("normal", box(GOLD, Color("ffe8aa"), 2, 4))
	b.add_theme_stylebox_override("hover", box(Color("ffe5a6"), PAPER, 2, 4))
	b.add_theme_stylebox_override("pressed", box(ICE, PAPER, 2, 4))
	for state in ["font_color","font_hover_color","font_focus_color","font_pressed_color"]:
		b.add_theme_color_override(state, INK)


static func star(canvas: CanvasItem, at: Vector2, radius: float, tint: Color) -> void:
	var points := PackedVector2Array()
	for i in 8:
		points.append(at + Vector2.RIGHT.rotated(i * PI / 4) * radius * (1.0 if i % 2 == 0 else 0.33))
	canvas.draw_colored_polygon(points, tint)


static func button(parent: Control, value: String, rect: Rect2, action: Callable, active := true) -> Button:
	var b := Button.new()
	b.text = value
	b.disabled = not active
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if active else Control.CURSOR_ARROW
	if active: b.pressed.connect(action)
	parent.add_child(b)
	b.position = rect.position
	b.size = rect.size
	return b
