class_name Shots
extends GpuRing
## Arrows and bolts. They are only pictures; the harm arrives with them as one sum for each volley.

class Volley:
	var time: float
	var part: BossPart
	var power: float
	var piercing: float
	var points: PackedVector3Array

var _flying: Array[Volley] = []

@onready var battle: Battle = owner


func volley(from: PackedVector3Array, part: BossPart, def: RegimentDef, now: float) -> void:
	var flat := def.arc_type == RegimentDef.Arc.FLAT_LOS
	var v := Volley.new()
	v.part = part
	v.power = from.size() * def.missile_damage
	v.piercing = def.armor_piercing
	for start in from:
		var goal := part.aim(battle.random)
		var far := start.distance_to(goal)
		var leaves := now + battle.random.randf() * 0.35
		var lands := leaves + far / (70.0 if flat else 34.0) + 0.1
		write(Vector4(start.x, start.y, start.z, leaves), Vector4(goal.x, goal.y, goal.z, lands),
			Vector4(far * (0.02 if flat else 0.16) + 0.5, 1.0 if flat else 0.0, 0.42 if flat else 0.13, 0.0))
		v.time = maxf(v.time, lands)
		if v.points.size() < 6: v.points.append(goal)
	_flying.append(v)


func tick(now: float) -> void:
	for k in range(_flying.size() - 1, -1, -1):
		var v := _flying[k]
		if v.time > now: continue
		_flying.remove_at(k)
		if v.part.is_broken(): continue
		var heavy := v.piercing > 0.5
		for p in v.points: battle.effects.sparks(p, 5 if heavy else 1, 9.0 if heavy else 5.0)
		if heavy: for p in v.points: battle.effects.chips(p, 5)
		v.part.hurt(v.power, v.piercing)
