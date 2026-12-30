@tool
class_name SegmentBar
extends Control
## A bar cut into segments. Small notches show where something happens, for example where the boss goes down.

@export var segments := 1: set = set_segments
@export var fill := Color(1.0, 0.36, 0.66): set = set_fill
@export var empty := Color(0.20, 0.145, 0.235)
var share := 1.0: set = set_share
var notches := PackedFloat32Array(): set = set_notches


func set_segments(n: int) -> void:
	segments = maxi(1, n)
	queue_redraw()


func set_fill(c: Color) -> void:
	fill = c
	queue_redraw()


func set_share(s: float) -> void:
	if is_equal_approx(share, s): return
	share = s
	queue_redraw()


func set_notches(n: PackedFloat32Array) -> void:
	notches = n
	queue_redraw()


func _draw() -> void:
	const INK := Color(0.045, 0.03, 0.07)
	draw_rect(Rect2(Vector2.ZERO, size), INK)
	var rim := 1.0 if size.y < 8.0 else 2.0 # thin bars keep some colour
	var inner := Rect2(Vector2.ONE * rim, size - Vector2.ONE * rim * 2.0)
	draw_rect(inner, empty)
	var full := Rect2(inner.position, Vector2(roundf(inner.size.x * share), inner.size.y))
	draw_rect(full, fill)
	draw_rect(Rect2(full.position, Vector2(full.size.x, minf(3.0, inner.size.y * 0.35))), fill.lightened(0.4))
	for i in range(1, segments): draw_rect(Rect2(inner.position.x + roundf(inner.size.x * i / segments) - 1, inner.position.y, 2, inner.size.y), INK)
	for n in notches:
		var x := inner.position.x + roundf(inner.size.x * n)
		draw_colored_polygon(PackedVector2Array([Vector2(x - 6, -3), Vector2(x + 6, -3), Vector2(x, 6)]), Color(1.0, 0.97, 0.82))
