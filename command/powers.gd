class_name Powers
extends RefCounted
## The commands of the standard bearers, and the resolve they cost. Without standard bearers who obey there are none.

signal used(power: PowerDef)

const MOST := 100.0

var battle: Battle
var known: Array[PowerDef] = []
var resolve := 0.0


func _init(b: Battle, all: Array[PowerDef]) -> void:
	battle = b
	known = all
	resolve = b.def.rules.resolve_start


func gain(points: float) -> void:
	resolve = clampf(resolve + points, 0.0, MOST)


func tick(dt: float) -> void:
	if battle.fighting() and bearer(): gain(battle.def.rules.resolve_grows * dt)


## The regiment that carries the standard, or null.
func bearer() -> Regiment:
	for r in battle.regiments: if r.def.aura_radius > 0.0 and r.obeys(): return r
	return null


## Everybody who would feel it now.
func touched(p: PowerDef, chosen: Array[Regiment]) -> Array[Regiment]:
	var from := bearer()
	if from == null: return []
	return battle.regiments.filter(func(r: Regiment) -> bool:
		if not r.is_alive() or not r.obeys() and not p.rallies: return false
		match p.reach:
			PowerDef.Reach.CHOSEN: return r in chosen
			PowerDef.Reach.SHOOTERS: return r.def.is_ranged()
		return r.middle.distance_to(from.middle) < from.def.aura_radius * p.wide)


func can(p: PowerDef, chosen: Array[Regiment]) -> bool:
	return battle.fighting() and resolve >= p.cost and not touched(p, chosen).is_empty()


## False when it cannot be used now. Works during the tactical pause.
func use(p: PowerDef, chosen: Array[Regiment]) -> bool:
	if not can(p, chosen): return false
	var who := touched(p, chosen)
	resolve -= p.cost
	for r in who: r.feel_power(p)
	battle.effects.lamp(battle.field.on_ground(bearer().middle, 8.0), 30.0, 0.8, Color(0.37, 0.9, 0.88))
	battle.said.emit("%s!" % p.title)
	used.emit(p)
	return true
