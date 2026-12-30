extends ColorRect
## The night behind the screens of the climb: rings of a star chart, small stars, the compass and the line below the title.

const UI := preload("res://ui/kit.gd")

## The part of the window that the screens use. It stays in the middle.
@export var frame: Control


func _ready() -> void:
	color = UI.INK
	resized.connect(queue_redraw)


func _draw() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 52
	var centre := size / 2
	const LINES := Color("59496863")
	for i in 24: draw_circle(centre, 868 - 30 * i, Color("563f7504"))
	for r: float in [303, 321, 490, 495, 690]: draw_arc(centre, r, 0, TAU, 180, LINES, 1.0, true)
	for i in 120:
		var way := Vector2.from_angle(i * TAU / 120)
		draw_line(centre + way * 490, centre + way * (478 if i % 5 == 0 else 485), LINES)
	for i in 460:
		var p := Vector2(random.randf() * size.x, random.randf() * size.y)
		if i % 23 == 0: UI.star(self, p, 4, Color("d5b8888a"))
		else: draw_rect(Rect2(p.round(), Vector2.ONE * (1 + i % 2)), Color("d7caf945"))
	var corner := ((size - frame.size) / 2).round()
	var emblem := corner + Vector2(37, 37)
	for r: float in [24, 28]: draw_arc(emblem, r, 0, TAU, 64, UI.GOLD, 1, true)
	for i in 4:
		var way := Vector2.from_angle(i * PI / 2 + PI / 4)
		draw_line(emblem + way * 13, emblem + way * 32, UI.GOLD, 2, true)
	UI.star(self, emblem, 36, UI.GOLD)
	UI.star(self, emblem, 17, UI.INK)
	UI.star(self, emblem, 9, UI.ICE)
	draw_line(corner + Vector2(4, 81), corner + Vector2(frame.size.x - 4, 81), Color("81687a"))
	for x: float in [4, frame.size.x - 4]: UI.star(self, corner + Vector2(x, 81), 6, UI.GOLD)
