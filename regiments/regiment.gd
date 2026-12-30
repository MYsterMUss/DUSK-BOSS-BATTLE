class_name Regiment
extends Target
## One regiment: its orders, its place, its spirit and its fighting. The player never commands single soldiers.

signal wiped
## It breaks and runs, it obeys again, or it has left the field.
signal routed
signal rallied
signal fled
signal leader_fell

enum Order { HOLD, MOVE, ATTACK, ROUT }

const THINK := 0.35 ## seconds between two looks at where the target went
const STRIKE_EVERY := 0.5
const MUZZLE := 1.6 ## missiles leave at this height

@onready var view: RegimentView = $View

var def: RegimentDef
var battle: Battle
var soldiers: Soldiers
var spirit: Spirit
var placement: Placement
## It belongs to the enemy army.
var hostile := false
## The formation it has now.
var form: FormationDef
var order := Order.HOLD
var target: Target
## Leg or arm of the target this regiment works on.
var limb := 0
## Where its soldiers really are: their middle, and how far the outermost is from it.
var middle := Vector2.ZERO
var spread := 0.0
## Friends stand in the line of fire of every machine.
var is_blocked := false
## Men (or machines) who left the field alive.
var ran_off := 0
var selected := false: set = set_selected
var hovered := false: set = set_hovered

var _think := 0.0
var _arrive := 0.0
var _reload := 0.0
var _strike := 0.0
var _gaps := false
var _near_commander := false
var _ground := 0.0
var _climbed := 0.0
## When the last blow of its own landed, where it stood before it ran, and what is left of the charge, 1 to 0.
var _hit_at := -99.0
var _run_from := Vector2.ZERO
var _charge := 0.0
## Commands that still work on it, and until when. Different ones add up.
var _powers: Dictionary[PowerDef, float] = {}


func setup(d: RegimentDef, where: Placement, b: Battle, is_hostile := false) -> void:
	def = d
	hostile = is_hostile
	battle = b
	placement = where
	form = where.form
	spirit = Spirit.new(battle.def.rules, def.base_leadership, def.fatigue_drain)
	soldiers = Soldiers.new(def.unit_count, def.hp_per_soldier, battle.random)
	if def.leader_health > 0.0: soldiers.hp[0] = def.leader_health
	_leader_to_the_front()
	var places := _places()
	for k in soldiers.count: soldiers.stand(soldiers.ranks[k], places[k], placement.facing(places[k]))
	_think = battle.random.randf() * THINK
	_reload = battle.random.randf() * def.reload_seconds
	view.setup(def, soldiers, battle.field, battle.def.land, battle.to_sun, Ramp.CRIMSON if hostile else def.cloth)
	_look_around()
	_climbed = 0.0


func count() -> int:
	return soldiers.alive()


## Men who are still on their feet, or who ran off the field. The dead of this very moment may still be in the ranks.
func survivors() -> int:
	var n := ran_off
	for i in soldiers.ranks: if soldiers.hp[i] > 0.0: n += 1
	return n


func is_alive() -> bool:
	return count() > 0


## Alive and not running away.
func obeys() -> bool:
	return is_alive() and order != Order.ROUT


## Its hero stands, or it has none and needs none.
func has_leader() -> bool:
	return is_alive() and (def.leader_health <= 0.0 or soldiers.hp[0] > 0.0)


## Still on the way to its place.
func is_marching() -> bool:
	return battle.clock.now < _arrive


func is_fighting() -> bool:
	return battle.clock.now - _hit_at < STRIKE_EVERY * 1.5


## Stands firm: thrown less far, and a blow of the boss comes back to it.
func is_braced() -> bool:
	return form.brace > 0.0 and obeys() and battle.clock.now >= _arrive + battle.def.rules.brace_seconds


# ---- as a target ----

func title() -> String:
	return def.title


func advice() -> String:
	return def.advice


func share() -> float:
	return float(count()) / def.unit_count


## Whoever runs is no longer worth an attack.
func is_broken() -> bool:
	return not obeys()


func is_open() -> bool:
	return obeys()


func foot(_limb: int) -> Vector2:
	return middle


func heart(_limb: int) -> Vector3:
	return battle.field.on_ground(middle, 1.2)


func aim(random: RandomNumberGenerator) -> Vector3:
	if not is_alive(): return heart(0)
	return battle.field.on_ground(soldiers.at(soldiers.ranks[random.randi() % count()], battle.clock.now), 0.9)


# ---- orders ----

func move_to(where: Placement) -> void:
	if not obeys(): return
	order = Order.MOVE
	target = null
	placement = where
	form = where.form
	view.show_fight(Vector2.ZERO, 0.0, false)
	if battle.started: _send(true)
	else: _deploy()


## Without a limb it takes the nearest one.
func attack(what: Target, which_limb := -1) -> void:
	if not obeys(): return
	order = Order.ATTACK
	target = what
	limb = which_limb if which_limb >= 0 else what.nearest_limb(middle)
	_chase(true)


func halt() -> void:
	if not obeys(): return
	order = Order.HOLD
	target = null
	view.show_fight(Vector2.ZERO, 0.0, false)
	placement = Placement.new(form, middle, placement.forward, form.clamp_files(placement.files, count()))
	_send(true)


## The same place in another formation. While it attacks it goes on with that instead.
func in_formation(next: FormationDef) -> Placement:
	return Placement.new(next, middle if placement.ring > 0.0 else placement.middle, placement.forward, next.default_files(count()))


func attack_in(next: FormationDef) -> void:
	if order != Order.ATTACK: return
	form = next
	placement = in_formation(next)
	_chase(true)


# ---- every moment of the battle ----

func tick(dt: float, now: float) -> void:
	if not is_alive(): return
	if not soldiers.landed(now).is_empty(): _gaps = true # they have to walk back to their places
	_think -= dt
	if _think <= 0.0:
		_think += THINK
		_look_around()
		if order == Order.ATTACK: _chase(false)
		if _gaps:
			_gaps = false
			soldiers.close_ranks()
			if order == Order.ROUT: _run()
			else: _send(false)
	if not battle.fighting(): return
	_feel(dt)
	if order == Order.ROUT:
		if now >= _arrive and not _gaps and not soldiers.is_anybody_in_the_air(): _leave()
		return
	if not _powers.is_empty(): _end_powers(now)
	_charge = maxf(0.0, _charge - dt / battle.def.rules.charge_seconds)
	_shoot(dt, now)
	_melee(dt, now)


func _process(_delta: float) -> void:
	view.refresh()


## Harm to everybody on this ground. Returns how many died. A blow of the boss brings its attack, the part that strikes, or both;
## without them it is friendly fire.
func suffer(area: StrikeArea, damage: float, knockback: float, now: float, attack_def: BossAttackDef = null, part: BossPart = null) -> int:
	if not is_alive() or not area.reaches(middle, spread + 2.0): return 0
	var rules := battle.def.rules
	var beam := attack_def != null and attack_def.is_beam()
	var armor := def.armor
	var flank := false
	if attack_def or part:
		var side := placement.forward.dot((battle.boss.flat - middle).normalized())
		flank = side < 0.25 and not form.all_round
		if side > 0.5 or form.all_round: armor *= form.front_armor
		elif flank: armor *= rules.flank_armor
	if not beam: armor += def.melee_defense * spirit.defense()
	var hard := damage * (form.beam_harm if beam else form.blow_harm) * _inspired(&"harm") * 100.0 / (100.0 + armor)
	var braced := is_braced()
	var back := _inspired(&"reflect")
	var thorns := back > 1.0 # they hold as if they were braced
	var share := maxf(form.brace, 0.6) if thorns else form.brace
	var firm := lerpf(1.0, maxf(def.brace_multiplier, 1.5 if thorns else 1.0), share)
	var led := def.leader_health > 0.0 and soldiers.hp[0] > 0.0
	var before := count()
	var dead := 0
	var struck := 0
	var held := 0
	for i in soldiers.ranks:
		if not soldiers.is_up(i): continue
		var at := soldiers.at(i, now)
		var depth := area.depth(at)
		if depth <= 0.0: continue
		struck += 1
		soldiers.hp[i] -= hard * lerpf(0.35, 1.0, depth)
		var dies := soldiers.hp[i] <= 0.0
		if dies: dead += 1
		elif knockback <= 0.0: continue
		var stands := thorns or braced and soldiers.is_standing(i, now)
		var away := at - (area.a if area.a == area.b else Geometry2D.get_closest_point_to_segment(at, area.a, area.b))
		if away.length() < 0.1: away = Vector2.from_angle(battle.random.randf() * TAU)
		var far := knockback * (0.4 + depth) * battle.random.randf_range(0.7, 1.3) / (def.mass * (firm if stands else 1.0) * (3.0 if i == 0 and led else 1.0))
		if stands and not dies:
			held += 1
			if far < rules.brace_holds: continue
		soldiers.throw(i, battle.field.inside(at + away.normalized() * far), now, clampf(0.45 + far * 0.07, 0.5, 1.5), battle.random.randf_range(-9.0, 9.0))
	if held and part and not beam: part.jolt(held * maxf(def.anti_large_bonus, 8.0 if thorns else 0.0) * share * rules.brace_reflect * back, def.armor_piercing)
	if struck: spirit.shock(float(dead) / def.unit_count * rules.loss_shock * (rules.flank_shock if flank else 1.0) + (attack_def.shock * struck / before if attack_def else 0.0))
	if dead: _gaps = true
	if led and soldiers.hp[0] <= 0.0: leader_fell.emit()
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
	if not is_marching(): _run_from = middle
	var ground := battle.field.height(middle)
	_climbed += maxf(0.0, ground - _ground)
	_ground = ground
	_near_commander = battle.is_near_commander(self)
	view.show_banner(battle.field.on_ground(middle), is_alive())


# ---- spirit ----

func _feel(dt: float) -> void:
	spirit.tire(dt, maxf(1.0, form.speed) if is_marching() else 0.0, is_fighting(), _climbed)
	_climbed = 0.0
	spirit.feel(dt, battle.boss.terror_at(middle) if battle.boss else 0.0, _near_commander, float(count()) / def.unit_count)
	if spirit.breaks():
		order = Order.ROUT
		target = null
		is_blocked = false
		view.show_fight(Vector2.ZERO, 0.0, false)
		view.show_rout(true)
		_run()
		routed.emit()
	elif spirit.rallies(): rally()


## It stands where it is, looks at the foe and obeys again.
func rally() -> void:
	spirit.routing = false
	order = Order.HOLD
	form = def.formation
	placement = Placement.new(form, middle, (battle.focus(middle, hostile) - middle).normalized(), form.default_files(count()))
	view.show_rout(false)
	_send(true)
	rallied.emit()


## Away from the foe to the edge of the field, each man for himself.
func _run() -> void:
	var now := battle.clock.now
	var foe := battle.focus(middle, hostile)
	var way := (middle - foe).normalized() if middle.distance_to(foe) > 0.1 else Vector2(0, -1 if hostile else 1)
	var far := INF
	for axis in 2: if absf(way[axis]) > 0.01: far = minf(far, (Battlefield.PLAY * signf(way[axis]) - middle[axis]) / way[axis])
	_arrive = now
	for i in soldiers.ranks:
		var aside := Vector2.from_angle(soldiers.seed_of(i) * TAU) * 4.0
		_arrive = maxf(_arrive, soldiers.march(i, battle.field.inside(soldiers.at(i, now) + way * (maxf(far, 0.0) + spread) + aside), now, _pace(), way))


func _leave() -> void:
	ran_off += count()
	if def.crew == 0 and not hostile: battle.fled += count()
	for i in soldiers.ranks: soldiers.vanish(i)
	soldiers.ranks.clear()
	view.show_banner(Vector3.ZERO, false)
	fled.emit()


## A command of the standard reaches it.
func feel_power(p: PowerDef) -> void:
	spirit.shock(-p.leadership)
	spirit.stamina = minf(100.0, spirit.stamina + p.stamina)
	if p.rallies and order == Order.ROUT:
		spirit.leadership = maxf(spirit.leadership, battle.def.rules.rally_at + 5.0)
		rally()
	if p.reloads: _reload = 0.0
	if p.heals > 0.0: for i in soldiers.ranks: if soldiers.hp[i] > 0.0: soldiers.hp[i] = lerpf(soldiers.hp[i], def.leader_health if i == 0 and def.leader_health > 0.0 else def.hp_per_soldier, p.heals)
	if p.revives > 0.0:
		var fallen := def.unit_count - count() - ran_off
		if soldiers.raise(ceili(fallen * p.revives), def.hp_per_soldier * 0.7, battle.clock.now, 1 if def.leader_health > 0.0 else 0) > 0: _gaps = true
	if p.seconds > 0.0:
		_powers[p] = battle.clock.now + p.seconds
		if p.speed != 1.0: _change_pace()


## Some command works on it now.
func is_inspired() -> bool:
	for p in _powers: if _powers[p] > battle.clock.now: return true
	return false


## All commands that work on it now, multiplied: harm, strength, speed, charge or reflect.
func _inspired(what: StringName) -> float:
	var out := 1.0
	for p in _powers: if _powers[p] > battle.clock.now: out *= p.get(what)
	return out


func _end_powers(now: float) -> void:
	for p: PowerDef in _powers.keys():
		if _powers[p] > now: continue
		_powers.erase(p)
		if p.speed != 1.0: _change_pace()


## Everybody goes on to the same place, faster or slower.
func _change_pace() -> void:
	if not is_marching(): return
	var now := battle.clock.now
	var pace := _pace()
	_arrive = now
	view.show_pace(pace)
	for i in soldiers.ranks:
		if not soldiers.is_up(i) or soldiers.is_standing(i, now): continue
		var o := i * Soldiers.STRIDE
		_arrive = maxf(_arrive, soldiers.march(i, soldiers.goal(i), now, pace, Vector2(soldiers.data[o + 8], soldiers.data[o + 9])))


func _strength() -> float:
	return _inspired(&"strength")


## Two words for its card.
func doing() -> String:
	if order == Order.ROUT: return "Running!"
	if is_blocked: return "Line blocked"
	if order == Order.ATTACK and target: return "To " + target.title().to_lower() if is_marching() else target.title()
	if is_marching(): return "Moving"
	return "Braced" if is_braced() else form.title


# ---- places ----

## A hero stands in the middle of the front, two steps ahead.
func _leader_to_the_front() -> void:
	if def.leader_health <= 0.0 or soldiers.hp[0] <= 0.0: return
	var now := soldiers.ranks.find(0)
	var first := form.rank_sizes(placement.files, count())[0] / 2
	if now < 0: return
	soldiers.ranks[now] = soldiers.ranks[first]
	soldiers.ranks[first] = 0


func _places() -> PackedVector2Array:
	var out := placement.places(count())
	if def.leader_health > 0.0 and placement.ring <= 0.0:
		var k := soldiers.ranks.find(0)
		if k >= 0: out[k] += placement.forward * 2.4
	return out


func _pace() -> float:
	return def.move_speed * spirit.speed() * _inspired(&"speed") * (1.0 if order == Order.ROUT else form.speed)


## Before the battle a regiment stands where it is put at once.
func _deploy() -> void:
	soldiers.sort_ranks(battle.clock.now, placement.forward, form.rank_sizes(placement.files, count()))
	_leader_to_the_front()
	var places := _places()
	for k in places.size(): soldiers.stand(soldiers.ranks[k], battle.field.inside(places[k]), placement.facing(places[k]))
	order = Order.HOLD
	_look_around()
	_climbed = 0.0


## Send everybody who is not on his way there already to his place. sort: give the places out again.
## marches: the regiment as a whole is on its way until the last one arrives. Filling gaps does not count.
func _send(sort: bool, marches := sort) -> void:
	var now := battle.clock.now
	var pace := _pace()
	if sort: soldiers.sort_ranks(now, (placement.middle - middle).normalized() if placement.ring > 0.0 else placement.forward, form.rank_sizes(placement.files, count()))
	if sort: _leader_to_the_front()
	var places := _places()
	if marches: _arrive = now
	view.show_pace(pace)
	for k in places.size():
		var i := soldiers.ranks[k]
		var place := battle.field.inside(places[k])
		if sort or soldiers.goal(i).distance_squared_to(place) > 0.02:
			var there := soldiers.march(i, place, now, pace, placement.facing(places[k]))
			if marches: _arrive = maxf(_arrive, there)


## Follow the target. Melee closes in on its foot, everybody else stops within range.
func _chase(fresh: bool) -> void:
	if target == null or target.is_broken():
		var next := battle.boss.part_behind(target) if target is BossPart else null
		if next == null: return halt()
		target = next
		limb = 0
		fresh = true
	var at := target.foot(limb)
	var want: Placement
	if def.is_ranged():
		var here := placement.middle
		var gap := here.distance_to(at)
		var look := (at - here).normalized()
		if gap > def.attack_range * 0.95: want = Placement.new(form, at - look * def.attack_range * 0.85, look, placement.files)
		elif gap < def.min_range: want = Placement.new(form, at - look * (def.min_range + 4.0), look, placement.files)
		elif absf(placement.forward.angle_to(look)) > 0.45: want = Placement.new(form, here, look, placement.files)
	else: want = _close_in(at, fresh)
	if want:
		placement = want
		_send(fresh, true)
	view.show_fight(at, target.foot_radius() + def.melee_reach, not def.is_ranged() and target.is_reachable() and target.is_open())


## A part that is weak from behind: around the boss first, in a wide bow. Null when the regiment is behind it.
func _go_around(fresh: bool) -> Placement:
	if not target is BossPart or (target as BossPart).def.rear_harm <= 1.0: return null
	var boss := battle.boss
	var mine := (middle - boss.flat).normalized()
	var off := mine.angle_to(-boss.forward())
	if absf(off) < 0.95: return null
	var files := form.default_files(count())
	var at := battle.field.inside(boss.flat + mine.rotated(signf(off) * minf(absf(off), 0.8)) * (17.0 + form.depth(files, count()) * 0.5))
	if not fresh and placement.ring <= 0.0 and placement.middle.distance_to(at) < 3.0: return placement
	return Placement.new(form, at, (at - middle).normalized() if at.distance_to(middle) > 1.0 else placement.forward, files)


## The place for melee, or null when it is there already.
func _close_in(goal: Vector2, fresh: bool) -> Placement:
	var bow := _go_around(fresh)
	if bow: return bow if bow != placement else null
	var place := battle.place_around(self)
	var side := Vector2.from_angle(place.x)
	var out := target.foot_radius() + 0.6 + (0.0 if target.is_reachable() else form.wait_distance) # wait outside until it goes down
	if form.wraps:
		if not fresh and placement.ring > 0.0 and placement.middle.distance_to(goal) < 0.7 and is_equal_approx(placement.ring, out) and absf(placement.forward.angle_to(-side)) < 0.25 and absf(placement.sector - place.y) < 0.1: return null
		return Placement.around(form, goal, -side, out, place.y, placement.files)
	var files := form.default_files(count())
	var deep := form.depth(files, count()) * 0.5
	if form.shape == FormationDef.Shape.WEDGE and target.is_reachable(): out = 0.0 # its point goes right in
	if not fresh and form.all_round: # it has no front, so it stays on its side, and stands while the foot is within its spears
		side = (placement.middle - goal).normalized()
		if absf(placement.middle.distance_to(goal) - out - deep) < def.melee_reach * 0.8: return null
	var at := goal + side * (out + deep)
	if not fresh and placement.ring <= 0.0 and placement.middle.distance_to(at) < 1.6 and absf(placement.forward.angle_to(-side)) < 0.25: return null
	return Placement.new(form, at, -side, files)


# ---- fighting ----

func _shoot(dt: float, now: float) -> void:
	if not def.is_ranged(): return
	_reload -= dt
	if _reload > 0.0 or is_marching() and not def.shoots_moving: return
	var what: Target = target if order == Order.ATTACK else battle.boss.default_part() if battle.boss else null
	if what is BossPart and not what.is_open(): what = battle.boss.guard_of(what)
	if what == null or not what.is_open(): return
	var near := what.nearest_limb(middle)
	var gap := what.foot(near).distance_to(middle)
	if gap > def.attack_range or gap < def.min_range: return
	var from := PackedVector3Array()
	var shut := 0
	for i in soldiers.ranks:
		if not soldiers.is_up(i): continue
		var start := battle.field.on_ground(soldiers.at(i, now), MUZZLE)
		if def.arc_type == RegimentDef.Arc.FLAT_LOS and battle.is_line_shut(start, what.heart(near), self): shut += 1
		else: from.append(start)
	var was := is_blocked
	is_blocked = from.is_empty() and shut > 0
	if is_blocked and not was: battle.said.emit("%s: our own men stand in the line of fire." % def.title)
	if from.is_empty():
		_reload = STRIKE_EVERY
		return
	_reload = def.reload_seconds * form.reload * spirit.reload() * battle.random.randf_range(0.95, 1.05)
	view.show_volley(now)
	battle.shots.volley(from, what, near, self, now, _strength())


func _melee(dt: float, now: float) -> void:
	_strike -= dt
	if _strike > 0.0: return
	_strike += STRIKE_EVERY
	if def.melee_attack <= 0.0 or def.is_ranged(): return
	var part := target as BossPart if order == Order.ATTACK else null
	if part == null or not part.is_reachable() or not part.is_open(): return
	var goal := part.foot(limb)
	var reach := part.foot_radius() + def.melee_reach
	if middle.distance_to(goal) > spread + reach: return
	var hands := 0
	for i in soldiers.ranks:
		if soldiers.is_up(i) and soldiers.at(i, now).distance_squared_to(goal) < reach * reach: hands += 1
	if hands == 0: return
	if def.leader_health > 0.0 and soldiers.is_up(0) and soldiers.at(0, now).distance_to(goal) < reach + 2.5: hands += int(def.leader_might)
	if not is_fighting() and is_marching() and middle.distance_to(_run_from) > battle.def.rules.charge_run and spirit.fatigue() < Spirit.Fatigue.TIRED:
		_charge = 1.0
		battle.charge_hit(self, goal)
	_hit_at = now
	var each := (def.melee_attack + def.anti_large_bonus) * form.attack + def.charge_bonus * form.charge * _charge * _inspired(&"charge")
	part.hurt(hands * each * spirit.attack() * _strength() * STRIKE_EVERY, def.armor_piercing, part.side(middle))


func set_selected(on: bool) -> void:
	selected = on
	_show_outline()


func set_hovered(on: bool) -> void:
	hovered = on
	_show_outline()


func _show_outline() -> void:
	view.show_outline(Color(1.0, 0.97, 0.82) if selected else Color(0.75, 0.85, 1.0) if hovered else Color(0, 0, 0, 0))
