class_name Mountain
extends Control
## The way up: one stop for each level, the giant at the top, and a flag where the army stands.

var levels := 6
var level := 0
var won := false

const STEP := 8.0 ## everything is drawn in squares of this size


func show_level(now: int, all: int, is_won := false) -> void:
	level = now
	levels = all
	won = is_won
	queue_redraw()


func stop(n: int) -> Vector2:
	var up := float(n) / maxi(1, levels - 1)
	return Vector2(size.x * (0.5 + 0.24 * sin(n * 2.1 + 0.6) * (1.0 - up)), lerpf(size.y * 0.90, size.y * 0.25, up)).snapped(Vector2.ONE * STEP)


func _draw() -> void:
	for band in 9: draw_rect(Rect2(0, size.y * band / 9.0, size.x, size.y / 9.0 + 1.0), Color(0.10, 0.13, 0.22).lerp(Color(0.62, 0.30, 0.36), pow(band / 8.0, 1.6)))
	_ridge(0.42, 0.10, Color(0.20, 0.19, 0.30), 3.0)
	var middle := size.x * 0.5
	var top := size.y * 0.17
	var y := top
	while y < size.y:
		var down := (y - top) / (size.y - top)
		var half := size.x * (0.05 + 0.50 * pow(down, 0.8))
		var left := snappedf(middle - half + sin(y * 0.043) * 14.0, STEP)
		var right := snappedf(middle + half + sin(y * 0.031 + 2.0) * 16.0, STEP)
		var body := Color(0.82, 0.86, 0.93) if down < 0.30 + 0.03 * sin(y) else Color(0.55, 0.40, 0.30) if down < 0.62 + 0.03 * sin(y * 0.7) else Color(0.24, 0.42, 0.18)
		draw_rect(Rect2(left, y, right - left, STEP), body)
		draw_rect(Rect2(lerpf(left, right, 0.62), y, (right - left) * 0.38, STEP), body.darkened(0.28))
		y += STEP
	const INK := Color(0.10, 0.06, 0.09)
	const PALE := Color(1.0, 0.95, 0.80)
	for n in levels - 1:
		var a := stop(n)
		var b := stop(n + 1)
		for k in range(1, 7):
			var p := a.lerp(b, k / 7.0).snapped(Vector2(4, 4))
			draw_rect(Rect2(p - Vector2(5, 4), Vector2(10, 8)), INK)
			draw_rect(Rect2(p - Vector2(3, 2), Vector2(6, 4)), Color(1.0, 0.72, 0.2) if n < level else PALE)
	for n in levels:
		var p := stop(n)
		if n == levels - 1: # the gate of the giant
			for part: Rect2 in [Rect2(-26, -34, 14, 46), Rect2(12, -34, 14, 46), Rect2(-32, -48, 64, 16)]:
				draw_rect(Rect2(p + part.position, part.size).grow(3), INK)
				draw_rect(Rect2(p + part.position, part.size), Color(0.42, 0.37, 0.44))
			draw_rect(Rect2(p + Vector2(-6, -24), Vector2(12, 18)), Color(0.35, 0.3, 0.35) if won else Color(1.0, 0.36, 0.66))
		else:
			draw_rect(Rect2(p - Vector2(13, 13), Vector2(26, 26)), INK)
			draw_rect(Rect2(p - Vector2(9, 9), Vector2(18, 18)), Color(1.0, 0.72, 0.2) if n < level or won else PALE if n == level else Color(0.45, 0.38, 0.40))
	var here := stop(mini(level, levels - 1)) + Vector2(20, 6)
	draw_rect(Rect2(here + Vector2(-2, -52), Vector2(8, 56)), INK)
	draw_rect(Rect2(here + Vector2(4, -52), Vector2(38, 26)), INK)
	draw_rect(Rect2(here + Vector2(6, -49), Vector2(33, 20)), Color(0.37, 0.90, 0.88))


func _ridge(high: float, rough: float, colour: Color, wave: float) -> void:
	var x := 0.0
	while x < size.x:
		var y := snappedf(size.y * (high + rough * sin(x / size.x * TAU * wave) + 0.03 * sin(x * 0.07)), STEP)
		draw_rect(Rect2(x, y, STEP, size.y - y), colour)
		x += STEP
