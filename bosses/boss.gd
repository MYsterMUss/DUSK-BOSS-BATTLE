class_name Boss
extends Node3D
## The rules every boss follows: parts, choosing attacks, telegraph, blow, stagger and death.
## What a boss can do comes from its BossDef. How it looks doing it comes from its BossRig.

signal part_broke(part: BossPart)
signal went_down
signal died

enum State { WAIT, ADVANCE, WINDUP, STRIKE, RECOVER, STAGGER, DEAD }

@export var rig: BossRig

var def: BossDef
var battle: Battle
var parts: Array[BossPart] = []
var phase := 1
var state := State.WAIT
var state_time := 0.0
var attack: BossAttackDef
var area: StrikeArea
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


func exposed(p: BossPart) -> bool:
	if battle.hero and p.def.vital and is_down(): return true
	return guard_of(p) == null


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
	area = null
	_go(State.STAGGER)
	went_down.emit()


func tick(dt: float) -> void:
	state_time += dt
	speed = move_toward(speed, 0.0, dt * 6.0)
	match state:
		State.ADVANCE: _advance(dt)
		State.WINDUP:
			if attack.aim == BossAttackDef.Aim.TARGET: _turn_to(area.centre(), dt * 1.5)
			if state_time >= attack.windup:
				_burn = 0.0
				_go(State.STRIKE)
				if not sweeping(): _impact()
		State.STRIKE:
			if sweeping(): _burn_lane(dt)
			if state_time >= attack.active:
				area = null
				_go(State.RECOVER)
		State.RECOVER: if state_time >= attack.recover: _go(State.ADVANCE)
		State.STAGGER: if state_time >= def.stagger_seconds: _go(State.ADVANCE)
	position = battle.field.on_ground(flat)
	position.y = maxf(position.y, -0.6)
	rotation.y = yaw
	rig.pose(dt)
	var hot := 1.0 if state == State.STAGGER or state == State.STRIKE else progress() if state == State.WINDUP else 0.0
	for p in parts: p.show_state(dt, hot, battle.pointed_part == p)


## Marks for the ground: the area, how much time has passed, and its kind.
func telegraph() -> Array:
	return [area, progress() if state == State.WINDUP else 1.0] if area and state in [State.WINDUP, State.STRIKE] else []


func footfall(at: Vector2) -> void:
	battle.foot_down(at, def.footfall_radius, def.footfall_damage)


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
	if _goal == null or not _goal.is_alive(): return
	var lame := parts.any(func(p: BossPart) -> bool: return p.def.carries and p.is_broken())
	var off := _turn_to(_goal.middle, dt)
	if flat.distance_to(_goal.middle) > def.keep_distance and off < 0.8:
		speed = move_toward(speed, def.walk_speed * (def.lame_speed if lame else 1.0), dt * 8.0)
	flat = battle.field.inside(flat + forward() * speed * dt)


## Turns towards a point. Returns how far off it still is.
func _turn_to(p: Vector2, dt: float) -> float:
	var off := wrapf(atan2(p.x - flat.x, p.y - flat.y) - yaw, -PI, PI)
	yaw = wrapf(yaw + clampf(off, -def.turn_speed * dt, def.turn_speed * dt), -PI, PI)
	return absf(off)


## Takes the attack that hits most soldiers for its cooldown. False when nothing is worth it.
func _choose() -> bool:
	var best := 0.0
	var left := maxi(1, battle.soldiers_left() / 4) # few are worth a blow when few are left
	var now := battle.clock.now
	for a in def.attacks:
		if not _available(a) or now < _ready_at[a.id] or a.needs_part != &"" and part(a.needs_part).is_broken(): continue
		for option in _options(a):
			var hits := battle.count_in(option)
			var score := hits * battle.random.randf_range(0.85, 1.15)
			if hits >= mini(a.worth, left) and score > best:
				best = score
				attack = a
				area = option
	if best == 0.0: return false
	_warn(attack, area)
	return true


func _warn(move: BossAttackDef, target: StrikeArea) -> void:
	attack = move
	area = target
	_ready_at[move.id] = battle.clock.now + move.cooldown
	_go(State.WINDUP)
	battle.windup_began(attack)


func _options(a: BossAttackDef) -> Array[StrikeArea]:
	var out: Array[StrikeArea] = []
	if a.aim == BossAttackDef.Aim.SELF:
		out.append(StrikeArea.circle(flat, a.radius))
		return out
	for r in battle.regiments:
		if not r.is_alive(): continue
		var way := r.middle - flat
		if way.length() < 0.5: continue
		if a.shape == BossAttackDef.Shape.CIRCLE:
			if way.length() - r.spread < a.max_range:
				out.append(StrikeArea.circle(flat + way.normalized() * clampf(way.length(), a.min_range, a.max_range), a.radius))
		elif way.length() > a.min_range and way.length() < a.max_range: # along the ranks, where it hurts most
			var along := r.placement.right().rotated(battle.random.randf_range(-0.35, 0.35)) * a.length * 0.5 * (-1.0 if battle.random.randf() < 0.5 else 1.0)
			out.append(StrikeArea.lane(r.middle - along, r.middle + along, a.width))
	return out


func _burn_lane(dt: float) -> void:
	beam_tip = area.a.lerp(area.b, progress())
	_turn_to(beam_tip, dt)
	_burn -= dt
	if _burn > 0.0: return
	_burn += 0.1
	battle.burn(StrikeArea.circle(beam_tip, attack.width * 0.5), attack)


func _on_part_broke(p: BossPart) -> void:
	var dies := parts.all(func(q: BossPart) -> bool: return q.is_broken() or not q.def.vital)
	if dies:
		area = null
		_go(State.DEAD)
	elif p.def.stagger_at.has(0.0): stagger()
	elif state == State.WINDUP and attack.needs_part == p.def.id:
		area = null
		_go(State.RECOVER)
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


func _available(a: BossAttackDef) -> bool:
	return phase >= a.first_phase


func sweeping() -> bool:
	return attack != null and attack.shape == BossAttackDef.Shape.LANE and attack.sweep


func _impact() -> void:
	battle.land_blow(area, attack)


func phase_label() -> String:
	return "" if def.phase_names.is_empty() else "%d  %s" % [phase, def.phase_names[phase - 1]]


## Origin is the firing position or the regiment centre at melee contact.
func hit_scale(_part: BossPart, _origin: Vector2, _lobbed: bool, _missile: bool) -> float:
	return 1.0


func melee_target(requested: BossPart, _from: Vector2) -> BossPart:
	return requested
