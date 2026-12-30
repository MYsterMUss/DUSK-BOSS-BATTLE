class_name Boss
extends Node3D
## The rules every boss follows: parts, choosing attacks, telegraph, blow, stagger and death.
## What a boss can do comes from its BossDef. How it looks doing it comes from its BossRig.

signal part_broke(part: BossPart)
signal went_down
## A braced regiment has worn this part down.
signal lost_balance(part: BossPart)
signal phase_began(phase: int)
signal died

enum State { WAIT, ADVANCE, WINDUP, STRIKE, RECOVER, STAGGER, DEAD }

@export var rig: BossRig

var def: BossDef
var battle: Battle
var parts: Array[BossPart] = []
var state := State.WAIT
var state_time := 0.0
var attack: BossAttackDef
var area: StrikeArea
## The other circles of an attack that lands in several places.
var more: Array[StrikeArea] = []
## 1 to 3, see BossDef.phase_at. It never goes back.
var phase := 1
## Braced regiments stand in its way.
var is_pinned := false
## Where it is on the ground, and where it looks: 0 is towards +z.
var flat := Vector2.ZERO
var yaw := 0.0
var speed := 0.0
## Tip of the beam on the ground while a lane burns.
var beam_tip := Vector2.ZERO

var _ready_at: Dictionary[StringName, float] = {}
var _decide := 0.0
var _burn := 0.0
var _goal: Regiment
## Seconds until a flying boss hits the ground, and where.
var _fall := 0.0
## Commands of a hero that work on it, and until when.
var _spells: Dictionary[PowerDef, float] = {}
## Whether it was in the air a moment ago. The part that carried it may be broken by now.
var _in_the_air := false
var _crash: StrikeArea


func setup(d: BossDef, b: Battle, at: Vector2) -> void:
	def = d
	battle = b
	flat = at
	rig.boss = self
	for p in def.parts:
		var node := find_child(String(p.id), true, false) as BossPart
		if node == null:
			push_error("The scene of %s has no BossPart node named %s" % [def.id, p.id])
			continue
		node.setup(p, self)
		node.broke.connect(_on_part_broke.bind(node))
		parts.append(node)
	for i in def.attacks.size(): _ready_at[def.attacks[i].id] = 2.0 + i * 2.5
	rig.pose(0.0)


func part(id: StringName) -> BossPart:
	for p in parts: if p.def.id == id: return p
	return null


func is_down() -> bool:
	return state == State.STAGGER


## Swords can reach that high.
func is_low() -> bool:
	if not def.flies: return true
	if _fall > 0.0: return false
	return is_down() or is_held() or state in [State.STRIKE, State.RECOVER] and attack.lands or is_lame() or not battle.has_shooters() # nobody can shoot: it comes down to end it


## The part that carries it is broken.
func is_lame() -> bool:
	return parts.any(func(p: BossPart) -> bool: return p.def.carries and p.is_broken())


# ---- what a hero does to it ----

func feel_power(p: PowerDef) -> void:
	_spells[p] = battle.clock.now + p.seconds


func _spell(does: Callable) -> bool:
	for p in _spells: if _spells[p] > battle.clock.now and does.call(p): return true
	return false


func is_held() -> bool:
	return _spell(func(p: PowerDef) -> bool: return p.holds)


func is_blind() -> bool:
	return _spell(func(p: PowerDef) -> bool: return p.blinds)


## How fast its time runs, and how many times harm counts.
func pace() -> float:
	var out := 1.0
	for p in _spells: if _spells[p] > battle.clock.now: out *= p.slows
	return out


func exposure() -> float:
	var out := 1.0
	for p in _spells: if _spells[p] > battle.clock.now: out *= p.exposes
	return out


## One word for the player, or nothing.
func plight() -> String:
	return "Held" if is_held() else "Blind" if is_blind() else "Slowed" if pace() < 1.0 else "Exposed" if exposure() > 1.0 else ""


## Health of all parts together, 1 to 0.
func health() -> float:
	var left := 0.0
	var all := 0.0
	for p in parts:
		left += p.hp
		all += p.def.hp
	return left / all


func is_fighting() -> bool:
	return state != State.WAIT and state != State.DEAD


func forward() -> Vector2:
	return Vector2(sin(yaw), cos(yaw))


## 0 to 1 through the present state, for attacks.
func progress() -> float:
	match state:
		State.WINDUP: return clampf(state_time / attack.windup, 0.0, 1.0)
		State.STRIKE: return clampf(state_time / attack.active, 0.0, 1.0)
		State.RECOVER: return clampf(state_time / attack.recover, 0.0, 1.0)
		State.STAGGER: return clampf(state_time / def.stagger_seconds, 0.0, 1.0)
	return 0.0


## What soldiers without a target shoot at: whatever opens the way to a vital part.
func default_part() -> BossPart:
	for p in parts: if p.def.vital and not p.is_broken(): return p if p.is_open() else guard_of(p)
	return null


func guard_of(p: BossPart) -> BossPart:
	var guard := part(p.def.guarded_by)
	return guard if guard and not guard.is_broken() else null


## The part that a broken one was covering.
func part_behind(p: BossPart) -> BossPart:
	for other in parts: if other.def.guarded_by == p.def.id and not other.is_broken(): return other
	return null


func wake() -> void:
	_go(State.ADVANCE)


func stagger() -> void:
	if state == State.DEAD: return
	if _in_the_air:
		_fall = def.fall_seconds
		_crash = StrikeArea.circle(flat, def.crash_radius)
	area = null
	more.clear()
	_go(State.STAGGER)
	went_down.emit()


func lose_balance(p: BossPart) -> void:
	if is_down() or state == State.DEAD: return
	stagger()
	lost_balance.emit(p)


## Leadership a second that a regiment here loses.
func terror_at(p: Vector2) -> float:
	if is_down() or not is_fighting(): return 0.0
	return def.terror * maxf(0.0, 1.0 - p.distance_to(flat) / def.terror_radius)


func tick(dt: float) -> void:
	if not _spells.is_empty(): dt *= pace()
	state_time += dt
	speed = move_toward(speed, 0.0, dt * 6.0)
	if is_fighting(): _look_at_phase()
	if _fall > 0.0:
		_fall -= dt
		if _fall <= 0.0: battle.crash(_crash, def.crash_damage)
	match state:
		State.ADVANCE: _advance(dt)
		State.WINDUP:
			if attack.aim == BossAttackDef.Aim.TARGET: _turn_to(area.b if attack.charges else area.centre(), dt * (4.0 if attack.charges else 1.5))
			if state_time >= attack.windup:
				_burn = 0.0
				_go(State.STRIKE)
				if area.shape == BossAttackDef.Shape.CIRCLE:
					var a := attack # a blow on braced spears can bring the boss down, and the others still land
					for where in marks(): battle.land_blow(where, a)
				elif attack.at_once: battle.sweep(area, attack)
		State.STRIKE:
			if area.shape == BossAttackDef.Shape.LANE and not attack.at_once: _burn_lane(dt)
			if state_time >= attack.active:
				area = null
				more.clear()
				_go(State.RECOVER)
		State.RECOVER: if state_time >= attack.recover: _go(State.ADVANCE)
		State.STAGGER: if state_time >= def.stagger_seconds: _go(State.ADVANCE)
	position = battle.field.on_ground(flat)
	position.y = maxf(position.y, -0.6)
	rotation.y = yaw
	rig.pose(dt)
	var hot := 1.0 if state == State.STAGGER or state == State.STRIKE else progress() if state == State.WINDUP else 0.0
	_in_the_air = not is_low()
	for p in parts: p.recover(dt)
	for p in parts: p.show_state(dt, hot, battle.pointed_part == p)


## Every place the present attack hits.
func marks() -> Array[StrikeArea]:
	var out: Array[StrikeArea] = []
	if area: out.append(area)
	out.append_array(more)
	return out


## Marks for the ground: each an area and how much of the warning has passed, 0 to 1.
func telegraph() -> Array[Array]:
	var out: Array[Array] = []
	if state in [State.WINDUP, State.STRIKE]: for a in marks(): out.append([a, progress() if state == State.WINDUP else 1.0])
	if _fall > 0.0: out.append([_crash, 1.0 - _fall / def.fall_seconds])
	return out


## Ground that nobody should stand on now.
func danger() -> Array[StrikeArea]:
	var out: Array[StrikeArea] = []
	for mark in telegraph(): out.append(mark[0])
	return out


func footfall(at: Vector2) -> void:
	var walks_on := parts.filter(func(p: BossPart) -> bool: return p.def.carries)
	battle.foot_down(at, def.footfall_radius, def.footfall_damage, walks_on[0] if walks_on else null)


func _go(next: State) -> void:
	state = next
	state_time = 0.0
	_decide = 0.0


func _advance(dt: float) -> void:
	_decide -= dt
	if _decide <= 0.0:
		_decide = 0.45
		if _choose(): return
		_goal = battle.nearest_regiment(flat)
	if is_held(): return
	if def.marches: return _march(dt)
	if _goal == null or not _goal.is_alive(): return
	var lame := is_lame()
	var off := _turn_to(_goal.middle, dt)
	if flat.distance_to(_goal.middle) > def.keep_distance and off < 0.8:
		speed = move_toward(speed, def.walk_speed * (def.lame_speed if lame else 1.0), dt * 8.0)
	flat = battle.field.inside(flat + forward() * speed * dt)


## Straight to the camp. Only braced regiments in front of it and broken legs slow it down.
func _march(dt: float) -> void:
	_turn_to(battle.def.camp, dt)
	is_pinned = battle.is_in_the_way(flat, forward())
	speed = move_toward(speed, def.walk_speed * (def.lame_speed if is_lame() else 1.0) * (def.pinned_speed if is_pinned else 1.0), dt * 8.0)
	flat = battle.field.inside(flat + forward() * speed * dt)
	if flat.distance_to(battle.def.camp) < def.keep_distance: battle.lose_camp()


func _look_at_phase() -> void:
	var left := health()
	var now := 1
	for limit in def.phase_at: if left < limit: now += 1
	if now <= phase: return
	phase = now
	phase_began.emit(phase)


## Turns towards a point. Returns how far off it still is.
func _turn_to(p: Vector2, dt: float) -> float:
	var off := wrapf(atan2(p.x - flat.x, p.y - flat.y) - yaw, -PI, PI)
	yaw = wrapf(yaw + clampf(off, -def.turn_speed * dt, def.turn_speed * dt), -PI, PI)
	return absf(off)


## Takes the attack that hits most soldiers for its cooldown. False when nothing is worth it.
func _choose() -> bool:
	if is_blind(): return false
	var best := 0.0
	var left := maxi(1, battle.soldiers_left() / 4) # few are worth a blow when few are left
	var now := battle.clock.now
	for a in def.attacks:
		if now < _ready_at[a.id] or a.needs_part != &"" and part(a.needs_part).is_broken() or a.from_phase > phase or a.charges and is_held(): continue
		for option in _options(a):
			var hits := battle.count_in(option)
			var score := hits * battle.random.randf_range(0.85, 1.15)
			if hits >= mini(a.worth, left) and score > best:
				best = score
				attack = a
				area = option
	if best == 0.0: return false
	more = _others(attack, area)
	_ready_at[attack.id] = now + attack.cooldown * pow(def.phase_haste, phase - 1)
	_go(State.WINDUP)
	battle.windup_began(attack)
	return true


func _options(a: BossAttackDef) -> Array[StrikeArea]:
	var out: Array[StrikeArea] = []
	if a.aim == BossAttackDef.Aim.SELF:
		out.append(StrikeArea.circle(flat, a.radius))
		return out
	if a.aim == BossAttackDef.Aim.BEHIND:
		out.append(StrikeArea.circle(flat - forward() * a.max_range, a.radius))
		return out
	for r in battle.regiments:
		if not r.is_alive(): continue
		var way := r.middle - flat
		if way.length() < 0.5: continue
		if a.front_only and absf(way.angle_to(forward())) > 0.6: continue
		if a.charges or a.at_once:
			if way.length() > a.min_range and way.length() < a.max_range: out.append(StrikeArea.lane(flat, battle.field.inside(flat + way.normalized() * a.length), a.width))
			continue
		if a.shape == BossAttackDef.Shape.CIRCLE:
			if way.length() - r.spread < a.max_range:
				out.append(StrikeArea.circle(flat + way.normalized() * clampf(way.length(), a.min_range, a.max_range), a.radius))
		elif way.length() > a.min_range and way.length() < a.max_range: # along the ranks, where it hurts most
			var along := r.placement.right().rotated(battle.random.randf_range(-0.35, 0.35)) * a.length * 0.5 * (-1.0 if battle.random.randf() < 0.5 else 1.0)
			out.append(StrikeArea.lane(r.middle - along, r.middle + along, a.width))
	return out


## The other circles of an attack with copies: on other regiments first, never on top of each other.
func _others(a: BossAttackDef, first: StrikeArea) -> Array[StrikeArea]:
	var out: Array[StrikeArea] = []
	if a.copies < 2: return out
	var near := battle.regiments.filter(func(r: Regiment) -> bool:
		var far := r.middle.distance_to(flat)
		return r.is_alive() and far > a.min_range - r.spread and far < a.max_range + r.spread)
	for n in a.copies * 6:
		if out.size() >= a.copies - 1 or near.is_empty(): break
		var r: Regiment = near[n % near.size()]
		var at := battle.field.inside(r.middle + Vector2.from_angle(battle.random.randf() * TAU) * battle.random.randf() * r.spread * 0.8)
		if at.distance_to(first.a) < a.radius * 1.5 or out.any(func(o: StrikeArea) -> bool: return at.distance_to(o.a) < a.radius * 1.5): continue
		out.append(StrikeArea.circle(at, a.radius))
	return out


func _burn_lane(dt: float) -> void:
	beam_tip = area.a.lerp(area.b, progress())
	if attack.charges: flat = beam_tip
	else: _turn_to(beam_tip, dt)
	_burn -= dt
	if _burn > 0.0: return
	_burn += 0.1
	battle.burn(StrikeArea.circle(beam_tip, attack.width * 0.5), attack)


func _on_part_broke(p: BossPart) -> void:
	var dies := parts.all(func(q: BossPart) -> bool: return q.is_broken() or not q.def.vital)
	if dies:
		area = null
		more.clear()
		_fall = 0.0
		_go(State.DEAD)
	elif p.def.stagger_at.has(0.0): stagger()
	part_broke.emit(p) # whoever listens sees the new state
	if dies: died.emit()


## The part under a line from the camera, or null.
func pick(from: Vector3, direction: Vector3) -> BossPart:
	var best: BossPart = null
	var near := INF
	for p in parts:
		if p.is_broken(): continue
		for b in p.blocks:
			if not b.visible: continue
			var d := b.hit_by(from, direction)
			if d >= 0.0 and d < near:
				near = d
				best = p
	return best
