class_name EnemyCommander
extends RefCounted
## Decides for the enemy army. It gives its orders through Commander, as the player does, and uses no chance: the same battle
## runs the same way again. Its numbers are in RulesDef, group "Enemy commander".

const CROWD := 2 ## so many regiments attack the same one, the next looks for another
const NEAR := 12.0 ## riders are at the side of their prey
const REACHED := 20.0 ## or so near that the way around is not worth it

var battle: Battle
var _wait := 0.0
## How long nobody but bows has been left.
var _only_bows := 0.0
## Riders on their way around, and whom they are after.
var _prey: Dictionary[Regiment, Regiment] = {}


func _init(b: Battle) -> void:
	battle = b


func tick(dt: float) -> void:
	_wait -= dt
	if _wait > 0.0: return
	_wait += battle.def.rules.enemy_thinks
	var free: Array[Regiment] = []
	_only_bows = 0.0 if battle.enemies.any(func(r: Regiment) -> bool: return r.obeys() and not r.def.is_ranged()) else _only_bows + battle.def.rules.enemy_thinks
	for r in battle.enemies:
		if not r.obeys() or r.is_blind(): continue
		if r.def.mounted: _ride(r)
		elif r.def.is_ranged() and _only_bows > battle.def.rules.enemy_patience: _run_in(r)
		elif r.def.is_ranged(): _attack(r, _nearest(r))
		elif not _meets_riders(r) and not _engages(r): free.append(r)
	_advance(free)


func _foes() -> Array[Regiment]:
	return battle.regiments.filter(func(r: Regiment) -> bool: return r.obeys())


func _nearest(to: Regiment, among: Array[Regiment] = _foes()) -> Regiment:
	var best: Regiment = null
	for r in among: if best == null or r.middle.distance_to(to.middle) < best.middle.distance_to(to.middle): best = r
	return best


## Only when it is new, or a regiment would never come to rest.
func _attack(r: Regiment, foe: Regiment) -> void:
	if foe and (r.target != foe or r.order != Regiment.Order.ATTACK): battle.commander.order_attack([r] as Array[Regiment], foe)


## Right in among the nearest: whoever stands next to an enemy strikes, also without an order to attack.
func _run_in(r: Regiment) -> void:
	var foe := _nearest(r)
	if foe == null: return
	var spot := Vector2.INF # where somebody stands, for the middle of a few machines is empty
	for i in foe.soldiers.ranks:
		var at := foe.soldiers.at(i, battle.clock.now)
		if at.distance_to(r.middle) < spot.distance_to(r.middle): spot = at
	if r.order != Regiment.Order.MOVE or r.placement.middle.distance_to(spot) > r.def.melee_reach: battle.commander.order_point([r] as Array[Regiment], spot)


## Spears turn to riders before those reach somebody else.
func _meets_riders(r: Regiment) -> bool:
	if r.def.role != RegimentDef.Role.SPEAR or r.is_fighting(): return false
	var rider := _nearest(r, _foes().filter(func(f: Regiment) -> bool: return f.def.mounted))
	if rider == null or rider.middle.distance_to(r.middle) > battle.def.rules.enemy_sees_riders: return false
	_attack(r, rider)
	return true


## Whoever is near enough attacks, but not everybody the same one.
func _engages(r: Regiment) -> bool:
	var reach := battle.def.rules.enemy_engage
	if r.target is Regiment and r.target.is_open() and r.is_fighting(): return true # it goes on with what it has begun
	var foes := _foes().filter(func(f: Regiment) -> bool:
		return f.middle.distance_to(r.middle) < reach and battle.enemies.reduce(func(n: int, e: Regiment) -> int: return n + int(e != r and e.obeys() and e.target == f and not e.def.is_ranged()), 0) < CROWD)
	if foes.is_empty(): return false
	_attack(r, _nearest(r, foes))
	return true


## The rest of the line goes forward together, a step at a time, so nobody arrives alone.
func _advance(line: Array[Regiment]) -> void:
	if line.is_empty() or line.any(func(r: Regiment) -> bool: return r.is_marching()): return
	var middle := Vector2.ZERO
	var wide := 0.0
	for r in line:
		middle += r.middle / line.size()
		wide += r.form.width(r.form.default_files(r.count())) + 2.5
	var goal := battle.focus(middle, true)
	var way := (goal - middle).normalized()
	var front := middle + way * minf(battle.def.rules.enemy_step, middle.distance_to(goal))
	var half := -way.orthogonal() * (wide - 2.5) * 0.5
	battle.commander.order_line(line, front - half, front + half)


## Around the side to whoever shoots, or into the back of whoever is busy.
func _ride(r: Regiment) -> void:
	var foes := _foes()
	if foes.is_empty(): return
	var prey: Regiment = _prey.get(r)
	if prey == null or not prey.obeys():
		var shooters := foes.filter(func(f: Regiment) -> bool: return f.def.is_ranged())
		var busy := foes.filter(func(f: Regiment) -> bool: return f.is_fighting() or f.is_struck())
		prey = _nearest(r, shooters if shooters else busy if busy else foes)
		_prey[r] = prey
	elif r.order == Regiment.Order.ATTACK and r.target == prey: return
	var side := -1.0 if r.middle.x < prey.middle.x else 1.0
	var beside := battle.field.inside(prey.middle + Vector2(side * battle.def.rules.enemy_wing, 0))
	var aside := absf(r.middle.x - beside.x)
	if r.middle.distance_to(prey.middle) < REACHED or r.middle.distance_to(beside) < NEAR: return _attack(r, prey)
	if aside > NEAR * 0.5: beside.y = move_toward(r.middle.y, beside.y, aside) # first out to the side, then forward: past the spears and not through them
	if r.order != Regiment.Order.MOVE or r.placement.middle.distance_to(beside) > 6.0: battle.commander.order_point([r] as Array[Regiment], beside)
