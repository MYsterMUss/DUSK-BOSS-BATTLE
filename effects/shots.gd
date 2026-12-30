class_name Shots
extends GpuRing
## Arrows, bolts and stones. They are only pictures; the harm arrives with them as one sum for each volley.
## Friends are hurt here, too: by a flat shot when they stepped into its line, by a high one when it falls short.

const WIDE := 7.0 ## a stray missile comes down at most this far outside the foot of its target

class Volley:
	var time: float
	var target: Target
	var by: RegimentDef
	var hostile: bool
	var from: Vector2
	var hits: int
	var power: float
	var piercing: float
	var side: float
	var points: PackedVector3Array
	## Where each hit of a machine comes down.
	var spots: PackedVector2Array
	## The command that called it down, or null.
	var star: PowerDef
	## Ground on which friends are hurt when it lands.
	var danger: Array[StrikeArea] = []

var _flying: Array[Volley] = []

@onready var battle: Battle = owner


func volley(from: PackedVector3Array, target: Target, limb: int, shooter: Regiment, now: float, strength := 1.0) -> void:
	var def := shooter.def
	var flat := def.arc_type == RegimentDef.Arc.FLAT_LOS
	var stone := def.role == RegimentDef.Role.ARC_ARTILLERY
	var v := Volley.new()
	v.target = target
	v.by = def
	v.hostile = shooter.hostile
	v.from = shooter.middle
	v.piercing = def.armor_piercing
	v.side = target.side(shooter.middle, not flat)
	var astray := minf(0.9, def.scatter + (0.0 if battle.boss == null or battle.boss.is_low() else battle.boss.def.wind * def.wind_share))
	for start in from:
		var goal := target.aim(battle.random)
		if flat:
			var line := battle.line_of_fire(start, target.heart(limb), def.friendly_fire_radius)
			if line: v.danger.append(line)
			v.hits += 1
			if def.crew > 0: v.spots.append(Vector2(goal.x, goal.z))
		elif battle.random.randf() < astray:
			var spot := target.foot(limb) + Vector2.from_angle(battle.random.randf() * TAU) * (target.foot_radius() + battle.random.randf() * WIDE)
			goal = battle.field.on_ground(spot)
			v.danger.append(StrikeArea.circle(spot, def.friendly_fire_radius))
		else:
			v.hits += 1
			if def.crew > 0: v.spots.append(Vector2(goal.x, goal.z))
		var far := start.distance_to(goal)
		var leaves := now + battle.random.randf() * 0.35
		var lands := leaves + far / (70.0 if flat else 26.0 if stone else 34.0) + 0.1
		write(Vector4(start.x, start.y, start.z, leaves), Vector4(goal.x, goal.y, goal.z, lands),
			Vector4(far * arc(def) + 0.5, 1.0 if flat else 2.0 if stone else 0.0, 0.42 if flat else 1.1 if stone else 0.13, 0.0))
		v.time = maxf(v.time, lands)
		if v.points.size() < 6: v.points.append(goal)
	v.power = v.hits * def.missile_damage * strength
	_flying.append(v)


## A star that a hero calls down on one target. The harm lands with it.
func call_star(target: Target, power: PowerDef, now: float) -> void:
	var goal := target.heart(0)
	var from := goal + Vector3(-22, 60, -18)
	var v := Volley.new()
	v.target = target
	v.star = power
	v.power = power.strikes
	v.piercing = power.pierces
	v.side = 1.0
	v.time = now + 0.9
	v.points = PackedVector3Array([goal, goal, goal])
	write(Vector4(from.x, from.y, from.z, now), Vector4(goal.x, goal.y, goal.z, v.time), Vector4(0.0, 3.0, 3.4, 0.0))
	_flying.append(v)


## One great stone, thrown by a boss. Only a picture: the boss does the harm.
func hurl(from: Vector3, to: Vector3, leaves: float, lands: float) -> void:
	write(Vector4(from.x, from.y, from.z, leaves), Vector4(to.x, to.y, to.z, lands), Vector4(from.distance_to(to) * 0.25 + 2.0, 2.0, 3.2, 0.0))


## Height of the arc as a share of the distance. The signs on the ground draw the same one.
static func arc(def: RegimentDef) -> float:
	return 0.02 if def.arc_type == RegimentDef.Arc.FLAT_LOS else 0.3 if def.role == RegimentDef.Role.ARC_ARTILLERY else 0.16


func tick(now: float) -> void:
	for k in range(_flying.size() - 1, -1, -1):
		var v := _flying[k]
		if v.time > now: continue
		_flying.remove_at(k)
		for area in v.danger: battle.friendly_fire(area, v.by, v.hostile)
		var heavy := v.by == null or v.by.crew > 0
		for p in v.points: battle.effects.sparks(p, 5 if heavy else 1, 9.0 if heavy else 5.0)
		if heavy: for p in v.points: battle.effects.chips(p, 5)
		v.target.land(v)
