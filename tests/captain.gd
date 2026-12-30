class_name Captain
extends RefCounted
## A simulated player, for tests and for tuning the numbers. Uses the same orders as the mouse.
## PASSIVE never gives an order. RUSH sends everybody at once and never looks back.
## STEADY plays the way the boss asks for: pin the legs, crack the chest from afar, leave the marks, charge while it is down.

enum Style { PASSIVE, RUSH, STEADY }

var battle: Battle
var commander: Commander
var style := Style.STEADY

var _next := 0.0
var _away: Dictionary[Regiment, bool] = {}


func _init(b: Battle, s: Style) -> void:
	battle = b
	commander = b.get_node("Commander")
	style = s


func _some(roles: Array) -> Array[Regiment]:
	return battle.regiments.filter(func(r: Regiment) -> bool: return r.is_alive() and r.def.role in roles)


func think() -> void:
	var now := battle.clock.now
	if style == Style.PASSIVE or now < _next: return
	var boss := battle.boss
	if style == Style.RUSH:
		_next = INF
		return commander.order_attack(battle.regiments, boss.default_part())
	_next = now + 0.4 # nobody reacts faster
	var danger := boss.area if boss.state in [Boss.State.WINDUP, Boss.State.STRIKE] else null
	for r in battle.regiments:
		if not r.is_alive(): continue
		if boss.def.id == &"bastion" and r.braced and boss.attack and boss.attack.id == &"ram": continue
		if danger and danger.reaches(r.middle, r.spread * 0.6):
			if _away.has(r): continue
			_away[r] = true
			var near := danger.a if danger.a == danger.b else Geometry2D.get_closest_point_to_segment(r.middle, danger.a, danger.b)
			var way := r.middle - near
			if way.length() < 1.0: way = (danger.b - danger.a).orthogonal() if danger.a != danger.b else r.middle - boss.flat + Vector2(0.1, 0)
			var goal := near + way.normalized() * (danger.radius + r.spread + 2.0)
			commander.order_point([r] as Array[Regiment], goal)
		elif danger == null: _away.erase(r)
	var free: Array[Regiment] = battle.regiments.filter(func(r: Regiment) -> bool: return r.is_alive() and not _away.has(r))
	if boss.def.id != &"trilith":
		_intercept(free)
		return
	var core := boss.part(&"CORE")
	var chest := boss.part(&"CHEST")
	var legs := boss.part(&"LEGS")
	for r in free:
		var want: BossPart
		if r.def.is_ranged(): want = core if core.is_open() else chest
		elif boss.is_down(): want = core if core.is_open() else chest
		elif r.def.role == RegimentDef.Role.SPEAR: want = legs if not legs.is_broken() else boss.part(&"ARMS") if not boss.part(&"ARMS").is_broken() else null
		if want == null: # swords wait out of reach for the next time it goes down
			if r.order == Regiment.Order.ATTACK or r.middle.distance_to(boss.flat) > 30.0: commander.order_point([r] as Array[Regiment], boss.flat + (r.middle - boss.flat).normalized() * 22.0)
		elif r.target != want or r.order != Regiment.Order.ATTACK: commander.order_attack([r] as Array[Regiment], want)


## Plays until somebody wins. Returns the seconds it took.
func play(limit := 420.0, step := 1.0 / 30.0) -> float:
	battle.begin()
	while not battle.over and battle.clock.now < limit:
		think()
		battle.tick(step)
	return battle.clock.now


func _intercept(free: Array[Regiment]) -> void:
	var boss := battle.boss
	var core := boss.part(&"CORE")
	for r in free:
		var want := core
		if boss.def.id == &"sentries": want = boss.default_part()
		if boss.def.id == &"orrery":
			if r.def.is_ranged():
				want = boss.default_part()
			elif not boss.is_down():
				if r.order == Regiment.Order.ATTACK: r.halt()
				continue
		elif boss.def.id == &"bastion":
			if r.def.role == RegimentDef.Role.SPEAR:
				if not r.braced:
					r.halt()
					r.braced = true
				continue
			if not r.def.is_ranged() and r.middle.y > boss.flat.y - 3:
				var side := signf(r.middle.x) if absf(r.middle.x) > 1.0 else 1.0
				if r.order != Regiment.Order.MOVE:
					commander.order_point([r] as Array[Regiment], boss.flat + Vector2(22 * side, -14))
				continue
			if r.def.is_ranged() and r.def.role != RegimentDef.Role.ARC_ARTILLERY and not boss.part(&"SKIDS").is_broken():
				want = boss.part(&"SKIDS")
		if want and (r.target != want or r.order != Regiment.Order.ATTACK):
			commander.order_attack([r] as Array[Regiment], want)
