class_name Signs
extends Control
## Drawn over the world: a ring on every part of the boss that can be aimed at, and the selection box.

@export var battle: Battle
@export var rig: CameraRig

const RING := 17.0

## Set by the commander while the player drags.
var box := Rect2(): set = set_box

## One ring for each limb of each part that can be hurt now.
class Ring:
	var part: BossPart
	var limb := 0
	var at := Vector2.ZERO

var _rings: Array[Ring] = []


func set_box(b: Rect2) -> void:
	box = b
	queue_redraw()


func _process(_delta: float) -> void:
	_rings.clear()
	if battle.boss and not battle.over:
		for p in battle.boss.parts:
			if not p.is_open(): continue
			for limb in p.limb_count():
				var heart := p.heart(limb)
				if rig.camera.is_position_behind(heart): continue
				var ring := Ring.new()
				ring.part = p
				ring.limb = limb
				ring.at = rig.camera.unproject_position(heart).round()
				_rings.append(ring)
	queue_redraw()


func _ring_at(screen: Vector2) -> Ring:
	for ring in _rings: if ring.at.distance_to(screen) < RING + 5.0: return ring
	return null


func part_at(screen: Vector2) -> BossPart:
	var ring := _ring_at(screen)
	return ring.part if ring else null


## The limb whose ring is there, or -1.
func limb_at(screen: Vector2) -> int:
	var ring := _ring_at(screen)
	return ring.limb if ring else -1


func _draw() -> void:
	if battle.hero:
		if battle.clock.paused and battle.started: draw_rect(Rect2(Vector2.ZERO, size), Color("88dfff99"), false, 9)
		if battle.clock.now < battle.hero.dome_until: _dome()
	const INK := Color(0.10, 0.06, 0.09)
	const PALE := Color(1.0, 0.97, 0.82)
	var font := get_theme_default_font()
	for ring in _rings:
		var p := ring.part
		var at := ring.at
		var hot := battle.pointed_part == p
		if battle.hero and battle.hero.mark == p and battle.clock.now < battle.hero.mark_until:
			draw_rect(Rect2(at - Vector2(23,23), Vector2(46,46)), Color("ffd271"), false, 2)
		var aimed := battle.regiments.any(func(r: Regiment) -> bool: return r.is_alive() and r.target == p and r.limb == ring.limb)
		var colour := Color(1.0, 0.36, 0.66) if p.def.vital else Color(1.0, 0.72, 0.2)
		var r := RING + (3.0 if hot else 0.0)
		draw_arc(at, r, 0, TAU, 40, INK, 9.0)
		draw_arc(at, r, 0, TAU, 40, Color(0.32, 0.26, 0.30), 4.0)
		draw_arc(at, r, -PI / 2, -PI / 2 + TAU * maxf(p.share(), 0.02), 40, PALE if hot else colour, 4.0)
		draw_circle(at, 3.5, INK)
		draw_circle(at, 2.0, PALE if hot or aimed else colour)
		if aimed: for k in 4: draw_line(at + Vector2.from_angle(k * PI / 2) * (r + 4), at + Vector2.from_angle(k * PI / 2) * (r + 10), PALE, 3.0)
		if hot:
			var text := p.def.title
			var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
			draw_string_outline(font, at + Vector2(-wide / 2, -r - 12), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, 8, INK)
			draw_string(font, at + Vector2(-wide / 2, -r - 12), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, PALE)
	if box.has_area():
		draw_rect(box, Color(1.0, 0.95, 0.7, 0.12))
		draw_rect(box, INK, false, 4.0)
		draw_rect(box, PALE, false, 2.0)


func _dome() -> void:
	var rim := PackedVector2Array()
	for i in 65:
		var point := battle.hero.dome + Vector2.from_angle(TAU * i / 64) * Vaelor.RADIUS
		var world := battle.field.on_ground(point, 0.3)
		if rig.camera.is_position_behind(world): return
		rim.append(rig.camera.unproject_position(world))
	draw_colored_polygon(rim.slice(0,64), Color("68edff24"))
	draw_polyline(rim, Color("ffcf70"), 3, true)
	var top := battle.field.on_ground(battle.hero.dome, 13)
	if rig.camera.is_position_behind(top): return
	for i in range(0,64,8):
		var arc := PackedVector2Array()
		for j in 17:
			var a := j * PI / 32
			var ground := battle.hero.dome + Vector2.from_angle(TAU * i / 64) * Vaelor.RADIUS * cos(a)
			var p := battle.field.on_ground(ground, 0.3 + 12.7 * sin(a))
			if rig.camera.is_position_behind(p): return
			arc.append(rig.camera.unproject_position(p))
		draw_polyline(arc, Color("ffcf7088"), 1.5, true)
