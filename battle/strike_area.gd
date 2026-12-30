class_name StrikeArea
extends RefCounted
## The ground an attack covers. The telegraph draws it and the attack uses it, so what you see is what is hit.

var shape: BossAttackDef.Shape
var a := Vector2.ZERO
var b := Vector2.ZERO
var radius := 1.0


static func circle(at: Vector2, r: float) -> StrikeArea:
	var s := StrikeArea.new()
	s.shape = BossAttackDef.Shape.CIRCLE
	s.a = at; s.b = at; s.radius = r
	return s


static func lane(from: Vector2, to: Vector2, width: float) -> StrikeArea:
	var s := StrikeArea.new()
	s.shape = BossAttackDef.Shape.LANE
	s.a = from; s.b = to; s.radius = width * 0.5
	return s


func centre() -> Vector2:
	return (a + b) * 0.5


## 0 outside, up to 1 in the middle.
func depth(p: Vector2) -> float:
	var near := a if a == b else Geometry2D.get_closest_point_to_segment(p, a, b)
	return maxf(0.0, 1.0 - p.distance_to(near) / radius)


func reaches(p: Vector2, extra: float) -> bool:
	var near := a if a == b else Geometry2D.get_closest_point_to_segment(p, a, b)
	return p.distance_to(near) < radius + extra
