class_name Powers
extends RefCounted
## The commands of the hero or of the standard bearers, and the resolve they cost. Nobody else can give them.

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


## The regiment that carries the standard, or null. A guard without its hero gives no commands.
func bearer() -> Regiment:
	for r in battle.regiments: if r.def.aura_radius > 0.0 and r.obeys() and r.has_leader(): return r
	return null


## Everybody who would feel it now.
func touched(p: PowerDef, chosen: Array[Regiment]) -> Array[Regiment]:
	var from := bearer()
	if from == null or p.reach == PowerDef.Reach.GIANT: return []
	return battle.regiments.filter(func(r: Regiment) -> bool:
		if not r.is_alive() or not r.obeys() and not p.rallies: return false
		match p.reach:
			PowerDef.Reach.CHOSEN: return r in chosen
			PowerDef.Reach.SHOOTERS: return r.def.is_ranged()
			PowerDef.Reach.ARMY: return true
		return r.middle.distance_to(from.middle) < from.def.aura_radius * p.wide)


func can(p: PowerDef, chosen: Array[Regiment]) -> bool:
	if not battle.fighting() or resolve < p.cost: return false
	return reaches_foe(p, chosen) if p.reach == PowerDef.Reach.GIANT else not touched(p, chosen).is_empty()


## The giant or the enemy regiment is near enough.
func reaches_foe(p: PowerDef, chosen: Array[Regiment]) -> bool:
	var from := bearer()
	if from == null: return false
	if battle.boss: return battle.boss.is_fighting() and from.middle.distance_to(battle.boss.flat) < p.distance
	var foe := prey(chosen)
	return foe != null and from.middle.distance_to(foe.middle) < p.distance


## The enemy regiment a command falls on: what the chosen regiments attack, or else the nearest one to the hero.
## Null against a giant.
func prey(chosen: Array[Regiment]) -> Regiment:
	if battle.boss: return null
	for r in chosen: if r.target is Regiment and r.target.is_open(): return r.target
	var foe := battle.nearest_foe(bearer()) if bearer() else null
	return foe if foe and foe.obeys() else null


## What a blow from the sky falls on: what the chosen regiments attack, or else the part everybody shoots at.
func aim(chosen: Array[Regiment]) -> Target:
	if battle.boss == null: return prey(chosen)
	for r in chosen: if r.target and r.target.is_open(): return r.target
	return battle.boss.default_part()


## False when it cannot be used now. Works during the tactical pause.
func use(p: PowerDef, chosen: Array[Regiment]) -> bool:
	if not can(p, chosen): return false
	var who := touched(p, chosen)
	resolve -= p.cost
	for r in who: r.feel_power(p)
	var foe := prey(chosen)
	battle.show_power(p, bearer().middle, bearer().def.aura_radius * p.wide, foe)
	if p.reach == PowerDef.Reach.GIANT:
		if p.strikes > 0.0: battle.shots.call_star(aim(chosen), p, battle.clock.now)
		if p.seconds > 0.0 and foe: foe.feel_power(p)
		elif p.seconds > 0.0: battle.boss.feel_power(p)
	battle.effects.lamp(battle.field.on_ground(bearer().middle, 8.0), 30.0, 0.8, Color(0.37, 0.9, 0.88))
	battle.said.emit(p.title.trim_suffix("!") + "!")
	used.emit(p)
	return true
