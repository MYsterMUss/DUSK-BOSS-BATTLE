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
## When the last blow of its own landed, when it was last hit by hand, where it stood before it ran, and what is left of the charge, 1 to 0.
var _hit_at := -99.0
var _struck_at := -99.0
var _run_from := Vector2.ZERO
var _charge := 0.0
## Its soldiers strike at another regiment.
var _in_melee := false
## How much nearer than usual it stands to its target, because nobody could reach it from there.
var _closer := 0.0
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
	if battle.boss == null: _strike = STRIKE_EVERY * fmod((battle.regiments.size() + battle.enemies.size()) * 0.618, 1.0) # not everybody in the same step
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


## On its way or, against men, just there: riders cover five units between two blows, so the first one may land a moment after the last step.
func _in_stride() -> bool:
	return battle.clock.now < _arrive + (0.0 if battle.boss else STRIKE_EVERY)


func is_fighting() -> bool:
	return battle.clock.now - _hit_at < STRIKE_EVERY * 1.5 / _inspired(&"slows")


## Others hit it by hand.
func is_struck() -> bool:
	return battle.clock.now - _struck_at < STRIKE_EVERY * 1.5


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


func ring(_limb: int) -> Vector3:
	return battle.field.on_ground(middle, 7.6)


func aim(random: RandomNumberGenerator) -> Vector3:
	if not is_alive(): return heart(0)
	return battle.field.on_ground(soldiers.at(soldiers.ranks[random.randi() % count()], battle.clock.now), 0.9)


## The way out of its front, rear or side, whichever this point lies before.
func face_towards(from: Vector2) -> Vector2:
	var ahead := placement.forward
	var right := placement.right()
	var way := from - middle
	var x := way.dot(right)
	var y := way.dot(ahead)
	if absf(x) / maxf(0.5, half_size_along(right)) > absf(y) / maxf(0.5, half_size_along(ahead)): return right * signf(x)
	return ahead if y >= 0.0 else -ahead


## How far its outermost rank or file is from its middle, for a way that face_towards() returned. The last rank is often not full,
## then the middle of the men is nearer to the front.
func half_size_along(way: Vector2) -> float:
	var ahead := way.dot(placement.forward)
	if absf(ahead) <= 0.7: return form.width(mini(placement.files, count())) * 0.5
	var sizes := form.rank_sizes(placement.files, count())
	var before := 0.0 # ranks between the front and the middle
	for k in sizes.size(): before += float(k * sizes[k]) / count()
	return (before if ahead > 0.0 else sizes.size() - 1 - before) * form.rank_spacing


# ---- what the hero of the other army does to it ----

func _under(does: StringName) -> bool:
	for p in _powers: if _powers[p] > battle.clock.now and p.get(does): return true
	return false


## Nobody can leave his place.
func is_held() -> bool:
	return _under(&"holds")


## It does not shoot or begin an attack.
func is_blind() -> bool:
	return _under(&"blinds")


## One word for the player, or nothing.
func plight() -> String:
	return "Held" if is_held() else "Blind" if is_blind() else "Slowed" if _inspired(&"slows") < 1.0 else "Exposed" if _inspired(&"exposes") > 1.0 else ""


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
	if not obeys() or is_blind(): return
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
	if not _powers.is_empty() and (order != Order.ROUT or battle.boss == null): _end_powers(now) # chains may hold one that runs
	if order == Order.ROUT:
		if now >= _arrive and not is_held() and not _gaps and not soldiers.is_anybody_in_the_air(): _leave()
		return
	_charge = maxf(0.0, _charge - dt / battle.def.rules.charge_seconds)
	var pace := _inspired(&"slows")
	_shoot(dt * pace, now)
	_melee(dt * pace, now)


func _process(_delta: float) -> void:
	view.refresh()


## Harm to everybody on this ground. Returns how many died. A blow of the boss brings its attack, the part that strikes, or both;
## without them it is friendly fire.
func suffer(area: StrikeArea, damage: float, knockback: float, now: float, attack_def: BossAttackDef = null, part: BossPart = null) -> int:
	if not is_alive() or not area.reaches(middle, spread + 2.0): return 0
	var rules := battle.def.rules
	var beam := attack_def != null and attack_def.is_beam()
	var aimed := attack_def != null or part != null # what falls on it by chance has no direction
	var flank := aimed and is_flank(battle.boss.flat)
	var armor := armor_from(battle.boss.flat, not beam) if aimed else def.armor + def.melee_defense * spirit.defense()
	var hard := damage * (form.beam_harm if beam else form.blow_harm) * _inspired(&"harm") * _inspired(&"exposes") * 100.0 / (100.0 + armor)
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
	if struck: _bear(dead, flank, led, attack_def.shock * struck / before if attack_def else 0.0)
	return dead


## Arrows hit men here and there. A bolt or a stone hurts everybody of this army where it comes down, whoever it was meant for.
func land(volley: Shots.Volley) -> void:
	if volley.star: return battle.star_falls(middle, volley.star)
	if volley.hits == 0: return
	var rules := battle.def.rules
	var each := volley.power / volley.hits
	for spot in volley.spots:
		for r in battle.friends_of(self): r.suffer(StrikeArea.circle(spot, volley.by.friendly_fire_radius), each * rules.machines_on_men, 5.0, battle.clock.now)
	if not volley.spots.is_empty(): return
	var up := Array(soldiers.ranks).filter(soldiers.is_up)
	if up.is_empty(): return
	var who := PackedInt32Array()
	for k in int(volley.hits * rules.arrows_through + battle.random.randf()): who.append(up[battle.random.randi() % up.size()])
	_wound(who, each * rules.missiles_on_men / rules.arrows_through, armor_from(volley.from, false, volley.piercing), volley.from)


## Blows of another regiment on these soldiers. A number may come twice, -1 is nobody. Returns how many died.
func take_blows(who: PackedInt32Array, each: float, piercing: float, by: Regiment) -> int:
	_struck_at = battle.clock.now
	return _wound(who, each, armor_from(by.middle, true, piercing), by.middle)


func _wound(who: PackedInt32Array, each: float, armor: float, from: Vector2) -> int:
	var now := battle.clock.now
	var hard := each * _inspired(&"harm") * _inspired(&"exposes") * 100.0 / (100.0 + armor)
	var led := def.leader_health > 0.0 and soldiers.hp[0] > 0.0
	var dead := 0
	for i in who:
		if i < 0 or soldiers.hp[i] <= 0.0: continue
		soldiers.hp[i] -= hard * battle.random.randf_range(0.0, 2.0) # or a whole rank would fall in the same moment
		if soldiers.hp[i] > 0.0: continue
		dead += 1
		var at := soldiers.at(i, now)
		soldiers.throw(i, battle.field.inside(at + (at - from).normalized() * battle.random.randf_range(0.3, 1.0)), now, battle.random.randf_range(0.35, 0.6), battle.random.randf_range(-9.0, 9.0))
	if dead: _bear(dead, is_flank(from), led)
	return dead


## What losses do to the regiment. led: its hero stood before. fright: courage it loses besides.
func _bear(dead: int, flank: bool, led: bool, fright := 0.0) -> void:
	var rules := battle.def.rules
	spirit.shock(float(dead) / def.unit_count * rules.loss_shock * (rules.flank_shock if flank else 1.0) + fright)
	if dead: _gaps = true
	if led and soldiers.hp[0] <= 0.0: leader_fell.emit()
	if dead and _all_dead():
		soldiers.close_ranks()
		view.show_banner(Vector3.ZERO, false)
		wiped.emit()


## Harm from there comes from the side or from behind.
func is_flank(from: Vector2) -> bool:
	return not form.all_round and _ahead(from) < 0.25


## Armour against harm from there. melee: a man can ward it off with his hands.
func armor_from(from: Vector2, melee: bool, piercing := 0.0) -> float:
	var armor := def.armor
	if form.all_round or _ahead(from) > 0.5: armor *= form.front_armor
	elif is_flank(from): armor *= battle.def.rules.flank_armor
	return armor * (1.0 - piercing) + (def.melee_defense * spirit.defense() if melee else 0.0)


## 1 straight ahead, 0 at its side, -1 behind it.
func _ahead(from: Vector2) -> float:
	return placement.forward.dot((from - middle).normalized())


func _all_dead() -> bool:
	for i in soldiers.ranks: if soldiers.hp[i] > 0.0: return false
	return true


func _look_around() -> void:
	var now := battle.clock.now
	middle = soldiers.middle(now)
	spread = 0.0
	for i in soldiers.ranks: spread = maxf(spread, middle.distance_squared_to(soldiers.at(i, now)))
	spread = sqrt(spread)
	if not _in_stride(): _run_from = middle
	var ground := battle.field.height(middle)
	_climbed += maxf(0.0, ground - _ground)
	_ground = ground
	_near_commander = battle.is_near_commander(self)
	view.show_banner(battle.field.on_ground(middle), is_alive())


# ---- spirit ----

func _feel(dt: float) -> void:
	spirit.tire(dt, maxf(1.0, form.speed) if is_marching() else 0.0, is_fighting(), _climbed)
	_climbed = 0.0
	spirit.feel(dt, battle.boss.terror_at(middle) if battle.boss else 0.0, _near_commander, float(count()) / def.unit_count, battle.boss != null or not is_fighting() and not is_struck())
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
	if is_held(): return # it runs when the chains end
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
		if p.speed != 1.0 or p.slows != 1.0: _change_pace()
		if p.holds: _stop()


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
		if p.speed != 1.0 or p.slows != 1.0: _change_pace()
		if not p.holds or is_held(): continue
		if order == Order.ROUT: _run()
		else: _send(true)


## Everybody stays where he is.
func _stop() -> void:
	var now := battle.clock.now
	_arrive = now
	for i in soldiers.ranks: if soldiers.is_up(i): soldiers.march(i, soldiers.at(i, now), now, 1.0, Vector2(soldiers.data[i * Soldiers.STRIDE + 8], soldiers.data[i * Soldiers.STRIDE + 9]))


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
	if plight(): return plight()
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
	return def.move_speed * spirit.speed() * _inspired(&"speed") * _inspired(&"slows") * (1.0 if order == Order.ROUT else form.speed)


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
	if is_held(): return # they go when the chains end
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
	if target is Regiment and not def.is_ranged():
		var stand := _face_up(target, fresh)
		if stand:
			placement = stand
			_send(fresh, true)
		return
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


## Its place before another regiment, front to front or at the side it came from. Null when it is there already.
func _face_up(foe: Regiment, fresh: bool) -> Placement:
	var files := form.default_files(count())
	var deep := 0.0 if form.shape == FormationDef.Shape.WEDGE else form.depth(files, count()) * 0.5 # a wedge goes right in
	var out := foe.face_towards(middle)
	if fresh: _closer = 0.0
	elif not is_fighting() and battle.clock.now > _arrive + 2.0 * STRIKE_EVERY: _closer += 0.6 # men who are squeezed or scattered do not stand where their ranks should be
	var stand := maxf(0.0, foe.half_size_along(out) + battle.def.rules.melee_gap + deep - _closer)
	var free := maxf(0.0, (middle - foe.middle).dot(out) - stand)
	if foe.target == self and foe.is_marching(): stand += free * 0.5 # both come: they meet halfway instead of running through each other
	var at := foe.middle + out * stand + out.orthogonal() * battle.beside(self, out)
	if not fresh and placement.middle.distance_to(at) < 0.5 and absf(placement.forward.angle_to(-out)) < 0.25: return null # a sword reaches only 0.6 further than the gap
	return Placement.new(form, at, -out, files)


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
	if is_blind() or _reload > 0.0 or is_marching() and not def.shoots_moving or is_fighting() or is_struck(): return
	var what: Target = target if order == Order.ATTACK else battle.boss.default_part() if battle.boss else battle.nearest_foe(self)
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
	if battle.boss == null: return _fight_men(now)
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
	_begin_blows(goal, now)
	part.hurt(hands * _blow(true), def.armor_piercing, part.side(middle))


## Returns true when it charges: the first contact after a run.
func _begin_blows(goal: Vector2, now: float) -> bool:
	var charges := not is_fighting() and _in_stride() and middle.distance_to(_run_from) > battle.def.rules.charge_run and spirit.fatigue() < Spirit.Fatigue.TIRED
	if charges:
		_charge = 1.0
		battle.charge_hit(self, goal)
	_hit_at = now
	return charges


## What one man does each time the regiment strikes.
func _blow(large: bool) -> float:
	return ((def.melee_attack + (def.anti_large_bonus if large else 0.0)) * form.attack + def.charge_bonus * form.charge * _charge * _inspired(&"charge")) * spirit.attack() * _strength() * STRIKE_EVERY


## Every man hits the soldier who is nearest to him. It strikes at its target, or else at the nearest foe within reach, so
## it also strikes back without an order. Machines do not.
func _fight_men(now: float) -> void:
	if def.melee_attack > 0.0 and def.crew == 0:
		var foes := battle.foes_of(self).filter(func(r: Regiment) -> bool: return r.is_alive() and r.middle.distance_to(middle) < spread + r.spread + def.melee_reach + 2.0)
		foes.sort_custom(func(a: Regiment, b: Regiment) -> bool: return _worth(a) < _worth(b))
		for foe: Regiment in foes: if _strike_at(foe, now): return
	if _in_melee:
		_in_melee = false
		view.show_fight(Vector2.ZERO, 0.0, false)


## The lower, the sooner it is struck: its target, then those who still fight, then those who run.
func _worth(foe: Regiment) -> float:
	return foe.middle.distance_to(middle) + (0.0 if foe == target else 200.0 if foe.obeys() else 400.0)


## False when nobody can reach it.
func _strike_at(foe: Regiment, now: float) -> bool:
	var men := PackedInt32Array()
	var spots := PackedVector2Array()
	for i in soldiers.ranks:
		if not soldiers.is_up(i): continue
		var at := soldiers.at(i, now)
		if at.distance_to(foe.middle) > foe.spread + def.melee_reach + 2.0: continue
		men.append(i)
		spots.append(at)
	var struck := foe.soldiers.nearest_to(spots, def.melee_reach, now)
	var hands := PackedInt32Array()
	for k in men.size(): if struck[k] >= 0: hands.append(men[k])
	if hands.is_empty(): return false
	if def.leader_health > 0.0 and soldiers.is_up(0):
		var near := foe.soldiers.around(soldiers.at(0, now), def.melee_reach + 2.5, now)
		if not near.is_empty(): for k in int(def.leader_might): struck.append(near[k % near.size()])
	var rules := battle.def.rules
	if _begin_blows(foe.middle, now) and foe.is_braced() and not foe.is_flank(middle): # it runs into their spears
		take_blows(hands, (foe.def.melee_attack + (foe.def.anti_large_bonus if def.mounted else 0.0)) * foe.form.brace * rules.brace_on_men, foe.def.armor_piercing, foe)
	foe.take_blows(struck, _blow(foe.def.mounted) * rules.melee_on_men, def.armor_piercing, self)
	var back := foe._inspired(&"reflect") - 1.0
	if back > 0.0: take_blows(hands, foe._blow(def.mounted) * rules.melee_on_men * back, foe.def.armor_piercing, foe)
	_in_melee = true
	view.show_fight(foe.middle, foe.spread + def.melee_reach, true)
	return true


func set_selected(on: bool) -> void:
	selected = on
	_show_outline()


func set_hovered(on: bool) -> void:
	hovered = on
	_show_outline()


func _show_outline() -> void:
	view.show_outline(Color(1.0, 0.97, 0.82) if selected else Color(0.75, 0.85, 1.0) if hovered else Color(0, 0, 0, 0))
