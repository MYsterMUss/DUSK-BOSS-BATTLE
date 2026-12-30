class_name Signs
extends Control
## Drawn over the world: a ring on every part of the boss or enemy regiment that can be aimed at, the spirit of each regiment, and the selection box.

@export var battle: Battle
@export var rig: CameraRig

const RING := 17.0
const COURAGE: Array[Color] = [Color(0.56, 0.86, 0.35), Color(1.0, 0.86, 0.32), Color(1.0, 0.5, 0.15), Color(1.0, 1.0, 1.0)]
const ENEMY := Color(0.95, 0.27, 0.22)
const STAMINA := Color(0.45, 0.78, 1.0)
const INK := Color(0.10, 0.06, 0.09)

## Set by the commander while the player drags.
var box := Rect2(): set = set_box

## One ring for each limb of each part that can be hurt now.
class Ring:
	var target: Target
	var limb := 0
	var at := Vector2.ZERO

var _rings: Array[Ring] = []


func set_box(b: Rect2) -> void:
	box = b
	queue_redraw()


func _process(_delta: float) -> void:
	_rings.clear()
	if not battle.over:
		for p in battle.targets():
			if not p.is_open(): continue
			for limb in p.limb_count():
				var heart := p.ring(limb)
				if rig.camera.is_position_behind(heart): continue
				var ring := Ring.new()
				ring.target = p
				ring.limb = limb
				ring.at = rig.camera.unproject_position(heart).round()
				_rings.append(ring)
	queue_redraw()


func _ring_at(screen: Vector2) -> Ring:
	for ring in _rings: if ring.at.distance_to(screen) < RING + 5.0: return ring
	return null


func target_at(screen: Vector2) -> Target:
	var ring := _ring_at(screen)
	return ring.target if ring else null


## The limb whose ring is there, or -1.
func limb_at(screen: Vector2) -> int:
	var ring := _ring_at(screen)
	return ring.limb if ring else -1


## An arrow in the colour of the hero, so nobody has to look for one head among a hundred.
func _mark_hero(r: Regiment) -> void:
	var at := rig.camera.unproject_position(battle.field.on_ground(r.soldiers.at(0, battle.clock.now), 5.4)).round()
	draw_colored_polygon(PackedVector2Array([at + Vector2(-11, -17), at + Vector2(11, -17), at + Vector2(11, -9), at + Vector2(0, 3), at + Vector2(-11, -9)]), INK)
	draw_colored_polygon(PackedVector2Array([at + Vector2(-8, -14), at + Vector2(8, -14), at + Vector2(8, -10), at + Vector2(0, -1), at + Vector2(-8, -10)]), Ramp.colour(r.def.cloth, 5))


## How much of a blow from the chosen regiments counts, when the side matters.
func _how_well(p: BossPart) -> String:
	if p.def.front_harm == 1.0 and p.def.rear_harm == 1.0: return ""
	for r in battle.regiments:
		if r.selected: return "  x%.1f from here" % p.side(r.middle, r.def.arc_type == RegimentDef.Arc.HIGH_ARC)
	return ""


## Courage and stamina. at: the upper left corner.
func _show_spirit(r: Regiment, at: Vector2) -> void:
	draw_rect(Rect2(at, Vector2(40, 11)), INK)
	draw_rect(Rect2(at + Vector2(2, 2), Vector2(roundf(36.0 * r.spirit.leadership / 100.0), 4)), COURAGE[r.spirit.courage()])
	draw_rect(Rect2(at + Vector2(2, 7), Vector2(roundf(36.0 * r.spirit.stamina / 100.0), 2)), STAMINA)


func _draw() -> void:
	const PALE := Color(1.0, 0.97, 0.82)
	var font := get_theme_default_font()
	if battle.clock.paused and battle.fighting(): draw_rect(Rect2(Vector2.ZERO, size), Color("88dfff99"), false, 9.0)
	if battle.started and not battle.over:
		for r in battle.regiments:
			if not r.is_alive(): continue
			var top := battle.field.on_ground(r.middle, 11.0 if r.def.aura_radius > 0.0 else 7.6)
			if rig.camera.is_position_behind(top): continue
			if r.def.leader_health > 0.0 and r.has_leader(): _mark_hero(r)
			var flag := rig.camera.unproject_position(top).round() - Vector2(20, 9)
			_show_spirit(r, flag)
			if r.is_inspired(): draw_rect(Rect2(flag - Vector2(3, 3), Vector2(46, 17)), Color(0.37, 0.9, 0.88), false, 2.0)
			if r.is_braced(): draw_rect(Rect2(flag - Vector2(1, 1), Vector2(42, 13)), Color(0.35, 0.68, 1.0), false, 2.0)
	for ring in _rings:
		var target := ring.target
		var p := target as BossPart # or null, when it is a regiment
		var at := ring.at
		var hot := battle.pointed == target
		var aimed := battle.regiments.any(func(r: Regiment) -> bool: return r.is_alive() and r.target == target and r.limb == ring.limb)
		var colour := ENEMY if p == null else Color(1.0, 0.36, 0.66) if p.def.vital else Color(1.0, 0.72, 0.2)
		var r := RING + (3.0 if hot else 0.0)
		draw_arc(at, r, 0, TAU, 40, INK, 9.0)
		draw_arc(at, r, 0, TAU, 40, Color(0.32, 0.26, 0.30), 4.0)
		draw_arc(at, r, -PI / 2, -PI / 2 + TAU * maxf(target.share(), 0.02), 40, PALE if hot else colour, 4.0)
		if p and p.def.posture > 0.0 and p.posture < p.def.posture * 0.98: draw_arc(at, r + 7.0, -PI / 2, -PI / 2 + TAU * maxf(0.0, 1.0 - p.posture / p.def.posture), 40, Color(0.35, 0.68, 1.0), 3.0)
		if p == null and battle.started: _show_spirit(target as Regiment, at + Vector2(-20, RING + 13))
		draw_circle(at, 3.5, INK)
		draw_circle(at, 2.0, PALE if hot or aimed else colour)
		if aimed: for k in 4: draw_line(at + Vector2.from_angle(k * PI / 2) * (r + 4), at + Vector2.from_angle(k * PI / 2) * (r + 10), PALE, 3.0)
		if hot:
			var text := target.title() + (_how_well(p) if p else "")
			var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
			draw_string_outline(font, at + Vector2(-wide / 2, -r - 12), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, 8, INK)
			draw_string(font, at + Vector2(-wide / 2, -r - 12), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, PALE)
	if box.has_area():
		draw_rect(box, Color(1.0, 0.95, 0.7, 0.12))
		draw_rect(box, INK, false, 4.0)
		draw_rect(box, PALE, false, 2.0)
