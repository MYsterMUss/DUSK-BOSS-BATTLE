class_name Battle
extends Node3D
## One battle. Builds land, army and boss from a BattleDef, moves them in a fixed order, and decides who wins.
## tick() does everything, so tests can run a whole battle without a screen.

signal began
signal ended(won: bool)
## One line for the player.
signal said(text: String)

@export var def: BattleDef

const LONGEST_STEP := 1.0 / 30.0
const REGIMENT := preload("res://regiments/regiment.tscn")

@onready var clock: BattleClock = $Clock
@onready var field: Battlefield = $Field
@onready var shots: Shots = $Shots
@onready var effects: Effects = $Effects
@onready var army: Node3D = $Army
@onready var sun: DirectionalLight3D = $Sun

var random := RandomNumberGenerator.new()
var regiments: Array[Regiment] = []
var boss: Boss
var to_sun := Vector3.UP
var started := false
var over := false
var won := false
## The part under the pointer. It lights up.
var pointed_part: BossPart

var hero: Vaelor
var floor_number := 0
var _mute := 0.0


func _ready() -> void:
	random.seed = def.field_seed * 7919 + 13
	to_sun = sun.global_basis.z
	field.build(def.field_seed, def.land)
	for m: MultiMeshInstance3D in [field.trees, field.grass]: (m.material_override as ShaderMaterial).set_shader_parameter("to_sun", to_sun)
	boss = def.boss.scene.instantiate()
	add_child(boss)
	boss.setup(def.boss, self, def.boss_at)
	boss.went_down.connect(func() -> void:
		if hero: hero.posture = 0.0)
	boss.part_broke.connect(_on_part_broke)
	boss.died.connect(_finish.bind(true))
	for p in boss.parts: p.cracked.connect(func() -> void: said.emit("%s: cracked. Its armour is weaker now." % p.def.title))
	for place in def.army:
		var r: Regiment = REGIMENT.instantiate()
		army.add_child(r)
		var f := place.def.formation
		var n := place.def.unit_count
		var files := f.clamp_files(place.files, n) if place.files else f.default_files(n)
		r.setup(place.def, Placement.new(place.at + Vector2(0, f.depth(files, n) * 0.5), Vector2(0, -1), files), self)
		r.wiped.connect(_on_wiped.bind(r))
		regiments.append(r)
	boss.tick(0.0)


func _process(delta: float) -> void:
	var left := delta
	while left > 0.0001:
		tick(minf(left, LONGEST_STEP))
		left -= LONGEST_STEP
	_mute = move_toward(_mute, 0.32 if started and not over else 0.0, 0.01)
	RenderingServer.global_shader_parameter_set(&"land_mute", _mute)


## The player has placed the army and starts the fight.
func begin() -> void:
	if started: return
	started = true
	clock.paused = false
	boss.wake()
	began.emit()


func fighting() -> bool:
	return started and not over


func tick(dt: float) -> void:
	clock.advance(dt)
	if hero and fighting(): hero.focus = minf(100, hero.focus + dt * (1.5 + hero.relics))
	boss.tick(dt)
	for r in regiments: r.tick(dt, clock.now)
	shots.tick(clock.now)
	effects.tick(dt)
	effects.show_beam(boss.rig.emitter(), field.on_ground(boss.beam_tip), boss.state == Boss.State.STRIKE and boss.sweeping())
	_show_marks()


# ---- what the boss does to the army ----

func _hurt_all(area: StrikeArea, damage: float, knockback: float, projectile := false) -> void:
	for r in regiments: r.suffer(area, damage, knockback, clock.now, projectile)


func land_blow(area: StrikeArea, attack: BossAttackDef) -> void:
	_hurt_all(area, attack.damage, attack.knockback, attack.projectile)
	field.fell(area.centre(), area.radius, effects)
	effects.shake = maxf(effects.shake, 1.0)
	effects.burst(area.centre(), area.radius * 0.75)
	effects.dust(area.centre(), area.radius, 30)
	effects.lamp(field.on_ground(area.centre(), 4.0), 20.0, 0.45)


func burn(area: StrikeArea, attack: BossAttackDef) -> void:
	for r in regiments: r.suffer(area, attack.damage, attack.knockback, clock.now, true)
	field.fell(area.centre(), area.radius + 0.5, effects)
	effects.shake = maxf(effects.shake, 0.3)
	effects.burst(area.centre(), 1.4)
	effects.sparks(field.on_ground(area.centre(), 0.6), 6, 16.0)


func foot_down(at: Vector2, radius: float, damage: float) -> void:
	_hurt_all(StrikeArea.circle(at, radius), damage, 4.0)
	field.fell(at, radius + 1.5, effects)
	effects.shake = maxf(effects.shake, 0.28)
	effects.dust(at, radius, 12)


# ---- what the boss sees ----

## About how many soldiers stand on this ground. Looks at every third one.
func count_in(area: StrikeArea) -> int:
	var n := 0
	for r in regiments:
		if not r.is_alive() or not area.reaches(r.middle, r.spread): continue
		for k in range(0, r.soldiers.ranks.size(), 3): if area.depth(r.soldiers.at(r.soldiers.ranks[k], clock.now)) > 0.0: n += 3 if r.def.crew == 0 else 12
	return n


func soldiers_left() -> int:
	var n := 0
	for r in regiments: if r.def.crew == 0: n += r.count()
	return n


func nearest_regiment(from: Vector2) -> Regiment:
	var best: Regiment = null
	for r in regiments: if r.is_alive() and (best == null or r.middle.distance_to(from) < best.middle.distance_to(from)): best = r
	return best


## Regiments that fight at the same limb share the circle around it. Returns the direction and the part of the circle for one of them.
func place_around(me: Regiment) -> Vector2:
	var foot := me.target.foot(me.limb)
	var here: Array[Regiment] = regiments.filter(func(r: Regiment) -> bool: return r.is_alive() and not r.def.is_ranged() and r.order == Regiment.Order.ATTACK and r.target == me.target and r.limb == me.limb)
	if here.size() < 2: return Vector2((me.middle - foot).angle(), 4.2)
	var mean := Vector2.ZERO
	for r in here: mean += (r.middle - foot).normalized()
	var centre := mean.angle()
	here.sort_custom(func(a: Regiment, b: Regiment) -> bool: return wrapf((a.middle - foot).angle() - centre, -PI, PI) < wrapf((b.middle - foot).angle() - centre, -PI, PI))
	var sector := minf(4.2, TAU * 0.95 / here.size())
	return Vector2(centre + (here.find(me) - (here.size() - 1) * 0.5) * sector, sector)


# ---- turning points ----

func windup_began(attack: BossAttackDef) -> void:
	if not attack.warning.is_empty():
		said.emit(attack.warning)
		return
	match attack.shape:
		BossAttackDef.Shape.LANE: said.emit("Beam! Clear the marked lane.")
		_: if attack.aim == BossAttackDef.Aim.SELF: said.emit("It raises a leg. Get out of the ring.")


func _on_part_broke(part: BossPart) -> void:
	var middle := boss.global_position + Vector3(0, 8, 0)
	for b in part.blocks: if b.visible and not b.core_piece: effects.shed(b, middle, 9.0)
	effects.shake = maxf(effects.shake, 1.0)
	effects.lamp(part.heart(0), 26.0, 0.8)
	if boss.state == Boss.State.DEAD:
		said.emit("%s falls!" % def.boss.title)
		return
	if boss.def.id == &"sentries":
		said.emit("%s destroyed!" % part.def.title)
		return
	if not boss.is_down():
		said.emit("%s broken!" % part.def.title)
		return
	var behind := boss.part_behind(part)
	said.emit("%s broken! The %s is open. Charge while it is down!" % [part.def.title, behind.def.title.to_lower()] if behind else "%s broken! It goes down." % part.def.title)


func _on_wiped(r: Regiment) -> void:
	said.emit("%s: wiped out." % r.def.title)
	if regiments.all(func(x: Regiment) -> bool: return not x.is_alive()): _finish(false)


func _finish(victory: bool) -> void:
	if over: return
	over = true
	won = victory
	if won:
		var middle := boss.global_position + Vector3(0, 6, 0)
		for p in boss.parts: for b in p.blocks: if b.visible and not b.core_piece: effects.shed(b, middle, 14.0)
		effects.shake = 1.6
		effects.lamp(middle, 45.0, 1.4)
		effects.burst(boss.flat, 11.0)
		for r in regiments: if r.is_alive(): r.halt()
	ended.emit(won)


func _show_marks() -> void:
	var areas := PackedVector4Array()
	var looks := PackedVector4Array()
	var mark := boss.telegraph()
	if not mark.is_empty():
		var a: StrikeArea = mark[0]
		areas.append(Vector4(a.a.x, a.a.y, a.b.x, a.b.y))
		looks.append(Vector4(a.radius, mark[1], 1.0 if a.shape == BossAttackDef.Shape.CIRCLE else 2.0, 0.0))
	while areas.size() < 8:
		areas.append(Vector4.ZERO)
		looks.append(Vector4.ZERO)
	field.show_marks(areas, looks)
