class_name Regiment
extends Node3D
## One regiment: its orders, its place and its fighting. The player never commands single soldiers.

signal wiped

enum Order { HOLD, MOVE, ATTACK }

const THINK := 0.35 ## seconds between two looks at where the target went
const STRIKE_EVERY := 0.5

@onready var view: RegimentView = $View

var def: RegimentDef
var battle: Battle
var soldiers: Soldiers
var placement: Placement
var order := Order.HOLD
var target: BossPart
## Leg or arm of the target this regiment works on.
var limb := 0
## Where its soldiers really are: their middle, and how far the outermost is from it.
var middle := Vector2.ZERO
var spread := 0.0
var selected := false: set = set_selected
var hovered := false: set = set_hovered

var _think := 0.0
var _arrive := 0.0
var braced := false
var charge_until := 0.0
var fatigue := 0.0
var _reload := 0.0
var _strike := 0.0
var _gaps := false


func setup(d: RegimentDef, where: Placement, b: Battle) -> void:
	def = d
	battle = b
	placement = where
	soldiers = Soldiers.new(def.unit_count, def.hp_per_soldier, battle.random)
	var places := placement.places(def, soldiers.count)
	for k in soldiers.count: soldiers.stand(soldiers.ranks[k], places[k], placement.facing(places[k]))
	_think = battle.random.randf() * THINK
	_reload = battle.random.randf() * def.reload_seconds
	view.setup(def, soldiers, battle.field, battle.def.land, battle.to_sun)
	_look_around()


func count() -> int:
	return soldiers.alive()


func is_alive() -> bool:
	return count() > 0


## Still on the way to its place.
func is_marching() -> bool:
	return battle.clock.now < _arrive


# ---- orders ----

func move_to(where: Placement) -> void:
	braced = false
	order = Order.MOVE
	target = null
	placement = where
	view.show_fight(Vector2.ZERO, 0.0, false)
	if battle.started: _send(true)
	else: _deploy()


## Without a limb it takes the nearest one.
func attack(part: BossPart, which_limb := -1) -> void:
	braced = false
	if def.role == RegimentDef.Role.CAVALRY and part.foot(0).distance_to(middle) > 12:
		charge_until = battle.clock.now + 6.0
	order = Order.ATTACK
	target = part
	limb = which_limb if which_limb >= 0 else part.nearest_limb(middle)
	_chase(true)


func halt() -> void:
	order = Order.HOLD
	target = null
	view.show_fight(Vector2.ZERO, 0.0, false)
	placement = Placement.new(middle, placement.forward, placement.files)
	_send(true)


# ---- every moment of the battle ----

func tick(dt: float, now: float) -> void:
	if not is_alive(): return
	if battle.hero and battle.fighting():
		fatigue = clampf(fatigue + dt * (def.fatigue_drain * 2 if is_marching() else -2.0), 0, 100)
	if not soldiers.landed(now).is_empty(): _gaps = true # they have to walk back to their places
	_think -= dt
	if _think <= 0.0:
		_think += THINK
		_look_around()
		if order == Order.ATTACK: _chase(false)
		if _gaps:
			_gaps = false
			soldiers.close_ranks()
			_send(false)
	if not battle.fighting(): return
	_shoot(dt, now)
	_melee(dt, now)


func _process(_delta: float) -> void:
	view.refresh()


## Harm to everybody on this ground. Returns how many died.
func suffer(area: StrikeArea, damage: float, knockback: float, now: float, beam := false) -> int:
	if not is_alive() or not area.reaches(middle, spread + 2.0): return 0
	var dead := 0
	var reflected := 0
	var brace := braced and not is_marching() and not beam
	var ward := beam and battle.hero and battle.regiments.any(func(r: Regiment) -> bool:
		return r.def.id == &"prism" and r.is_alive() and r.middle.distance_to(middle) <= 14)
	var hinge := brace and battle.hero and battle.hero.hinge
	var hard := damage * 100.0 / (100.0 + def.armor + (25 if hinge else 0))
	for i in soldiers.ranks:
		if soldiers.hp[i] <= 0.0 or soldiers.mode(i) != Soldiers.Mode.MARCH: continue
		var at := soldiers.at(i, now)
		var depth := area.depth(at)
		if depth <= 0.0: continue
		if brace: reflected += 1
		var covered := beam and battle.hero and now < battle.hero.dome_until and at.distance_to(battle.hero.dome) <= Vaelor.RADIUS
		soldiers.hp[i] -= hard * (0.4 if covered else 0.8 if ward else 1.0) * lerpf(0.35, 1.0, depth)
		if soldiers.hp[i] <= 0.0: dead += 1
		if hinge and (battle.boss.flat - middle).dot(placement.forward) > 0:
			if soldiers.hp[i] <= 0.0: soldiers.throw(i, at, now, 0.5, 0.0)
			continue
		var away := at - (area.a if area.a == area.b else Geometry2D.get_closest_point_to_segment(at, area.a, area.b))
		if away.length() < 0.1: away = Vector2.from_angle(battle.random.randf() * TAU)
		var far := knockback * (0.4 + depth) * battle.random.randf_range(0.7, 1.3) / def.mass / (def.brace_multiplier if brace else 1.0)
		soldiers.throw(i, battle.field.inside(at + away.normalized() * far), now, clampf(0.45 + far * 0.07, 0.5, 1.5), battle.random.randf_range(-9.0, 9.0))
	if reflected and battle.hero: battle.hero.reflect(battle, minf(50, reflected * 4))
	if dead: _gaps = true
	if dead and _all_dead():
		soldiers.close_ranks()
		view.show_banner(Vector3.ZERO, false)
		wiped.emit()
	return dead


func _all_dead() -> bool:
	for i in soldiers.ranks: if soldiers.hp[i] > 0.0: return false
	return true


func _look_around() -> void:
	var now := battle.clock.now
	middle = soldiers.middle(now)
	spread = 0.0
	for i in soldiers.ranks: spread = maxf(spread, middle.distance_squared_to(soldiers.at(i, now)))
	spread = sqrt(spread)
	view.show_banner(battle.field.on_ground(middle), is_alive())


## Before the battle a regiment stands where it is put at once.
func _deploy() -> void:
	soldiers.sort_ranks(battle.clock.now, placement.forward, placement.files)
	var places := placement.places(def, count())
	for k in places.size(): soldiers.stand(soldiers.ranks[k], battle.field.inside(places[k]), placement.facing(places[k]))
	order = Order.HOLD
	_look_around()


## Send everybody who is not on his way there already to his place.
func _send(sort: bool) -> void:
	var now := battle.clock.now
	var places := placement.places(def, count())
	if sort: soldiers.sort_ranks(now, (placement.middle - middle).normalized() if placement.ring > 0.0 else placement.forward, placement.files)
	_arrive = now
	for k in places.size():
		var i := soldiers.ranks[k]
		var place := battle.field.inside(places[k])
		if sort or soldiers.goal(i).distance_squared_to(place) > 0.02:
			_arrive = maxf(_arrive, soldiers.march(i, place, now, def.move_speed, placement.facing(places[k])))


## Follow the target. Melee wraps around its foot, everybody else stops within range.
func _chase(fresh: bool) -> void:
	if target == null or target.is_broken():
		var next := battle.boss.part_behind(target) if target else null
		if next == null: return halt()
		target = next
		limb = 0
		fresh = true
	var foot := target.foot(limb)
	var want: Placement
	if def.is_ranged():
		var here := placement.middle
		var gap := here.distance_to(foot)
		var look := (foot - here).normalized()
		if gap > def.attack_range * 0.95: want = Placement.new(foot - look * def.attack_range * 0.85, look, placement.files)
		elif absf(placement.forward.angle_to(look)) > 0.45: want = Placement.new(here, look, placement.files)
	else:
		var place := battle.place_around(self)
		var out := target.def.foot_radius + 0.6 + (0.0 if target.is_reachable() else 5.0) # wait outside until it goes down
		want = Placement.around(foot, -Vector2.from_angle(place.x), out, place.y, placement.files)
		if not fresh and placement.ring > 0.0 and placement.middle.distance_to(foot) < 0.7 and is_equal_approx(placement.ring, out) and absf(placement.forward.angle_to(want.forward)) < 0.25 and absf(placement.sector - want.sector) < 0.1: want = null
	if want:
		placement = want
		_send(fresh)
	view.show_fight(foot, target.def.foot_radius + def.melee_reach, not def.is_ranged() and target.is_reachable() and target.is_open())


func _shoot(dt: float, now: float) -> void:
	if not def.is_ranged(): return
	var aura := battle.hero and middle.distance_to(Vaelor.STATION) <= 45
	_reload -= dt * (1.1 if aura else 1.0) * (0.8 if fatigue >= 66 else 1.0)
	if _reload > 0.0 or is_marching(): return
	var part := target if order == Order.ATTACK else battle.boss.default_part()
	if part == null: return
	if not part.is_open(): part = battle.boss.guard_of(part)
	if part == null or part.foot(part.nearest_limb(middle)).distance_to(middle) > def.attack_range: return
	_reload = def.reload_seconds * battle.random.randf_range(0.95, 1.05)
	view.show_volley(now)
	var from := PackedVector3Array()
	for i in soldiers.ranks:
		if soldiers.hp[i] > 0.0 and soldiers.mode(i) == Soldiers.Mode.MARCH: from.append(battle.field.on_ground(soldiers.at(i, now), 1.6))
	if not from.is_empty(): battle.shots.volley(from, part, def, now)


func _melee(dt: float, now: float) -> void:
	_strike -= dt
	if _strike > 0.0: return
	_strike += STRIKE_EVERY
	if def.melee_attack <= 0.0 or def.is_ranged(): return
	var part := target if order == Order.ATTACK else null
	if part == null or not part.is_reachable() or not part.is_open(): return
	var foot := part.foot(limb)
	var reach := part.def.foot_radius + def.melee_reach
	if middle.distance_to(foot) > spread + reach: return
	var hands := 0
	for i in soldiers.ranks:
		if soldiers.hp[i] > 0.0 and soldiers.mode(i) == Soldiers.Mode.MARCH and soldiers.at(i, now).distance_squared_to(foot) < reach * reach: hands += 1
	if hands:
		var bonus := def.charge_bonus if now < charge_until and fatigue < 66 else 0.0
		var power := hands * ((def.melee_attack + def.anti_large_bonus) * STRIKE_EVERY + bonus)
		part.hurt(power * battle.boss.hit_scale(part, middle, false, false), def.armor_piercing)
		charge_until = 0.0


func set_selected(on: bool) -> void:
	selected = on
	_show_outline()


func set_hovered(on: bool) -> void:
	hovered = on
	_show_outline()


func _show_outline() -> void:
	view.show_outline(Color(1.0, 0.97, 0.82) if selected else Color(0.75, 0.85, 1.0) if hovered else Color(0, 0, 0, 0))
