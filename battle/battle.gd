class_name Battle
extends Node3D
## One battle. Builds land, armies and boss from a BattleDef, moves them in a fixed order, and decides who wins.
## tick() does everything, so tests can run a whole battle without a screen.

signal began
signal ended(won: bool)
## One line for the player.
signal said(text: String)
## The player has read how it ended. In a run the climb goes on, a single battle starts again.
signal left

@export var def: BattleDef

const LONGEST_STEP := 1.0 / 30.0
const REGIMENT := preload("res://regiments/regiment.tscn")

@onready var clock: BattleClock = $Clock
@onready var field: Battlefield = $Field
@onready var shots: Shots = $Shots
@onready var effects: Effects = $Effects
@onready var army: Node3D = $Army
@onready var sun: DirectionalLight3D = $Sun
@onready var commander: Commander = $Commander

var random := RandomNumberGenerator.new()
## The army of the player.
var regiments: Array[Regiment] = []
## The other army, or nobody. Then there is a boss.
var enemies: Array[Regiment] = []
## Regiments that broke once already. A second time gives nobody heart, or one that comes back could be milked.
var _broken: Array[Regiment] = []
## Leads them. Null against a boss.
var enemy_commander: EnemyCommander
var boss: Boss
var powers: Powers
var to_sun := Vector3.UP
var started := false
var over := false
## Set when the battle ends in a way that is not plain.
var why := ""
var won := false
## Soldiers who ran off the field, and soldiers our own missiles killed.
var fled := 0
var killed_by_friends := 0
## The target under the pointer. It lights up.
var pointed: Target

const HEAD := 2.2 ## a missile higher than this passes over soldiers

var _mute := 0.0
var _complain_at := -99.0
## Rings that run over the ground when a command is given: place, radius, when.
var _waves: Array[Vector4] = []


func _ready() -> void:
	random.seed = def.field_seed * 7919 + 13
	to_sun = sun.global_basis.z
	field.build(def.field_seed, def.land)
	for m: MultiMeshInstance3D in [field.trees, field.grass]: (m.material_override as ShaderMaterial).set_shader_parameter("to_sun", to_sun)
	if def.boss: _bring_boss()
	for place in def.army: _bring_regiment(place, false)
	if def.enemy: for place in def.enemy.line_up(def.enemy_size, def.enemy_at): _bring_regiment(place, true)
	if def.enemy: enemy_commander = EnemyCommander.new(self)
	powers = Powers.new(self, def.rules.powers)
	if boss: boss.tick(0.0)


func _bring_boss() -> void:
	boss = def.boss.scene.instantiate()
	add_child(boss)
	boss.setup(def.boss, self, def.boss_at)
	boss.part_broke.connect(_on_part_broke)
	boss.lost_balance.connect(func(p: BossPart) -> void: said.emit("The spears hold! It stumbles over its %s." % p.def.title.to_lower()))
	boss.phase_began.connect(func(n: int) -> void: if not over: said.emit("%s rages. Phase %d!" % [def.boss.title, n]))
	if def.boss.marches: _pitch_camp()
	boss.died.connect(_finish.bind(true))
	for p in boss.parts: p.cracked.connect(func() -> void: said.emit("%s: cracked. Its armour is weaker now." % p.def.title))


## Our own look north, the others south.
func _bring_regiment(place: RegimentPlacement, hostile: bool) -> void:
	var r: Regiment = REGIMENT.instantiate()
	army.add_child(r)
	var f := place.def.formation
	var n := place.def.unit_count
	var files := f.clamp_files(place.files, n) if place.files else f.default_files(n)
	var ahead := Vector2(0, 1 if hostile else -1)
	r.setup(place.def, Placement.new(f, place.at - ahead * f.depth(files, n) * 0.5, ahead, files), self, hostile)
	r.wiped.connect(_on_lost.bind(r, "wiped out."))
	r.fled.connect(_on_lost.bind(r, "they have left the field."))
	r.routed.connect(_on_routed.bind(r))
	r.leader_fell.connect(_on_leader_fell.bind(r))
	r.rallied.connect(func() -> void: if not over: said.emit(("%s: they come back." if hostile else "%s: rallied. They await your orders.") % r.def.title))
	(enemies if hostile else regiments).append(r)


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
	if boss: boss.wake()
	began.emit()


func fighting() -> bool:
	return started and not over


func tick(dt: float) -> void:
	clock.advance(dt)
	powers.tick(dt)
	if boss: boss.tick(dt)
	if enemy_commander and fighting(): enemy_commander.tick(dt)
	for r in regiments: r.tick(dt, clock.now)
	for r in enemies: r.tick(dt, clock.now)
	shots.tick(clock.now)
	effects.tick(dt)
	if boss: effects.show_beam(boss.rig.emitter(), field.on_ground(boss.beam_tip), boss.state == Boss.State.STRIKE and boss.attack.is_beam())
	_show_marks()


# ---- who stands where ----

func friends_of(r: Regiment) -> Array[Regiment]:
	return enemies if r.hostile else regiments


func foes_of(r: Regiment) -> Array[Regiment]:
	return regiments if r.hostile else enemies


## What a regiment of this side looks at, and runs away from: the boss, or the nearest foe.
func focus(from: Vector2, hostile: bool) -> Vector2:
	if boss: return boss.flat
	var foe := _nearest(from, regiments if hostile else enemies)
	return foe.middle if foe else from + Vector2(0, 10 if hostile else -10)


# ---- what the boss does to the army ----

func _hurt_all(area: StrikeArea, damage: float, knockback: float, attack: BossAttackDef, part: BossPart) -> void:
	for r in regiments: r.suffer(area, damage, knockback, clock.now, attack, part)


func land_blow(area: StrikeArea, attack: BossAttackDef) -> void:
	_hurt_all(area, attack.damage, attack.knockback, attack, boss.part(attack.needs_part))
	field.fell(area.centre(), area.radius, effects)
	effects.shake = maxf(effects.shake, 1.0)
	effects.burst(area.centre(), area.radius * 0.75)
	effects.dust(area.centre(), area.radius, 30)
	effects.lamp(field.on_ground(area.centre(), 4.0), 20.0, 0.45)


## A whole lane at once: a gust.
func sweep(area: StrikeArea, attack: BossAttackDef) -> void:
	_hurt_all(area, attack.damage, attack.knockback, attack, null)
	effects.shake = maxf(effects.shake, 0.4)
	for k in 7: effects.dust(area.a.lerp(area.b, (k + 0.5) / 7.0), area.radius * 0.8, 9)


## A flying boss hits the ground.
func crash(area: StrikeArea, damage: float) -> void:
	_hurt_all(area, damage, 9.0, null, null)
	field.fell(area.a, area.radius, effects)
	effects.shake = 1.5
	effects.burst(area.a, area.radius * 0.8)
	effects.dust(area.a, area.radius * 1.3, 40)


func burn(area: StrikeArea, attack: BossAttackDef) -> void:
	_hurt_all(area, attack.damage, attack.knockback, attack, boss.part(attack.needs_part) if attack.charges else null)
	field.fell(area.centre(), area.radius + 0.5, effects)
	effects.shake = maxf(effects.shake, 0.3)
	if attack.charges: return effects.dust(area.centre(), area.radius, 8)
	effects.burst(area.centre(), 1.4)
	effects.sparks(field.on_ground(area.centre(), 0.6), 6, 16.0)


func foot_down(at: Vector2, radius: float, damage: float, part: BossPart) -> void:
	_hurt_all(StrikeArea.circle(at, radius), damage, 4.0, null, part)
	field.fell(at, radius + 1.5, effects)
	effects.shake = maxf(effects.shake, 0.28)
	effects.dust(at, radius, 12)


# ---- what the army does to itself ----

## The ground a flat shot crosses so low that it would hit a man, or null.
func line_of_fire(from: Vector3, goal: Vector3, half_width: float) -> StrikeArea:
	var a := Vector2(from.x, from.z)
	var b := Vector2(goal.x, goal.z)
	var starts := from.y - field.height(a)
	var ends := goal.y - field.height(b)
	var low := 1.0 if ends <= HEAD else clampf((HEAD - starts) / (ends - starts), 0.0, 1.0)
	return StrikeArea.lane(a, a.lerp(b, low), half_width * 2.0) if low > 0.0 else null


func is_line_shut(from: Vector3, goal: Vector3, shooter: Regiment) -> bool:
	var line := line_of_fire(from, goal, shooter.def.friendly_fire_radius)
	if line == null: return false
	for r in friends_of(shooter):
		if r == shooter or not r.is_alive() or not line.reaches(r.middle, r.spread + 1.0): continue
		for i in r.soldiers.ranks: if r.soldiers.is_up(i) and line.depth(r.soldiers.at(i, clock.now)) > 0.0: return true
	return false


## hostile: the enemy army hits its own.
func friendly_fire(area: StrikeArea, by: RegimentDef, hostile := false) -> void:
	for r in enemies if hostile else regiments:
		if r.def == by and by.crew > 0: continue # a crew keeps clear of its own machines
		var dead := r.suffer(area, by.missile_damage, 5.0 if by.crew > 0 else 0.0, clock.now)
		if hostile: continue
		killed_by_friends += dead
		if dead and by.crew > 0 and clock.now > _complain_at and not over:
			_complain_at = clock.now + 8.0
			said.emit("%s: our own %s hit us!" % [r.def.title, by.title.to_lower()])


## A star comes down on a regiment: it hurts everybody there, of both armies.
func star_falls(at: Vector2, star: PowerDef) -> void:
	var area := StrikeArea.circle(at, star.strike_radius)
	for r in regiments + enemies: r.suffer(area, star.strike_harm, 6.0, clock.now)
	field.fell(at, area.radius * 0.6, effects)
	effects.shake = maxf(effects.shake, 0.8)
	effects.burst(at, area.radius * 0.75)
	effects.dust(at, area.radius, 24)
	effects.lamp(field.on_ground(at, 4.0), 20.0, 0.5)


func is_near_commander(me: Regiment) -> bool:
	return friends_of(me).any(func(r: Regiment) -> bool: return r.def.aura_radius > 0.0 and r.obeys() and r.middle.distance_to(me.middle) < r.def.aura_radius)


func charge_hit(r: Regiment, at: Vector2) -> void:
	effects.dust(at + (r.middle - at).normalized() * 4.0, 3.0, 10)
	effects.shake = maxf(effects.shake, 0.15 * r.form.charge)


# ---- what the boss sees ----

## About how many soldiers stand on this ground. Looks at every third one.
func count_in(area: StrikeArea) -> int:
	var n := 0
	for r in regiments:
		if not r.is_alive() or not area.reaches(r.middle, r.spread): continue
		for k in range(0, r.soldiers.ranks.size(), 3): if area.depth(r.soldiers.at(r.soldiers.ranks[k], clock.now)) > 0.0: n += 3 if r.def.crew == 0 else 12
	return n


func has_shooters() -> bool:
	return regiments.any(func(r: Regiment) -> bool: return r.obeys() and r.def.is_ranged())


## Braced regiments right in front of a boss that marches.
func is_in_the_way(at: Vector2, way: Vector2) -> bool:
	return regiments.any(func(r: Regiment) -> bool: return r.is_braced() and (r.middle - at).dot(way) > 0.0 and r.middle.distance_to(at + way * 7.0) < r.spread + 5.0)


func soldiers_left() -> int:
	var n := 0
	for r in regiments: if r.def.crew == 0: n += r.count()
	return n


func nearest_regiment(from: Vector2) -> Regiment:
	return _nearest(from, regiments)


## The nearest foe of a regiment, first of all one that obeys. Null when nobody is left.
func nearest_foe(of: Regiment) -> Regiment:
	return _nearest(of.middle, foes_of(of))


func _nearest(from: Vector2, among: Array[Regiment]) -> Regiment:
	var best: Regiment = null
	for r in among:
		if not r.is_alive(): continue
		if best == null or r.obeys() and not best.obeys(): best = r # those who run are not worth the way
		elif r.obeys() == best.obeys() and r.middle.distance_to(from) < best.middle.distance_to(from): best = r
	return best


## Everything the player can attack.
func targets() -> Array[Target]:
	var out: Array[Target] = []
	out.assign(boss.parts if boss else enemies)
	return out


## Regiments that fight at the same limb share the circle around it. Returns the direction and the part of the circle for one of them.
func place_around(me: Regiment) -> Vector2:
	var foot := me.target.foot(me.limb)
	var behind := me.target is BossPart and (me.target as BossPart).def.rear_harm > 1.0
	var here: Array[Regiment] = regiments.filter(func(r: Regiment) -> bool: return r.is_alive() and not r.def.is_ranged() and r.order == Regiment.Order.ATTACK and r.target == me.target and r.limb == me.limb)
	if here.size() < 2: return Vector2((-boss.forward()).angle(), 2.6) if behind else Vector2((me.middle - foot).angle(), 4.2)
	var mean := Vector2.ZERO
	for r in here: mean += (r.middle - foot).normalized()
	var centre := (-boss.forward()).angle() if behind else mean.angle()
	here.sort_custom(func(a: Regiment, b: Regiment) -> bool: return wrapf((a.middle - foot).angle() - centre, -PI, PI) < wrapf((b.middle - foot).angle() - centre, -PI, PI))
	var sector := minf(2.6, 3.4 / here.size()) if behind else minf(4.2, TAU * 0.95 / here.size())
	return Vector2(centre + (here.find(me) - (here.size() - 1) * 0.5) * sector, sector)


## Regiments that attack the same enemy from the same side stand beside each other. Returns how far along that side
## this one stands from the middle of the enemy. face: what face_towards() of the enemy says.
func beside(me: Regiment, face: Vector2) -> float:
	var foe := me.target as Regiment
	var along := face.orthogonal()
	var here: Array[Regiment] = friends_of(me).filter(func(r: Regiment) -> bool: return r == me or r.obeys() and not r.def.is_ranged() and r.order == Regiment.Order.ATTACK and r.target == foe and foe.face_towards(r.middle).dot(face) > 0.9)
	if here.size() < 2: return 0.0
	here.sort_custom(func(a: Regiment, b: Regiment) -> bool: return along.dot(a.middle) < along.dot(b.middle))
	var ends := 0.0
	var mine := 0.0
	for r in here:
		var wide := r.form.width(r.form.default_files(r.count())) + 2.5
		if r == me: mine = ends + wide * 0.5
		ends += wide
	return mine - ends * 0.5


# ---- turning points ----

func windup_began(attack: BossAttackDef) -> void:
	if attack.warning: said.emit(attack.warning)
	if attack.thrown: for a in boss.marks(): shots.hurl(boss.rig.emitter(), field.on_ground(a.centre()), clock.now + attack.windup * 0.4, clock.now + attack.windup)


func _on_part_broke(part: BossPart) -> void:
	powers.gain(def.rules.resolve_for_part)
	for r in regiments: if r.is_alive(): r.spirit.shock(-def.rules.cheer)
	var middle := boss.global_position + Vector3(0, 8, 0)
	for b in part.blocks: if b.visible and not b.core_piece: effects.shed(b, middle, 9.0)
	effects.shake = maxf(effects.shake, 1.0)
	effects.lamp(part.heart(0), 26.0, 0.8)
	if boss.state == Boss.State.DEAD:
		said.emit("%s falls!" % def.boss.title)
		return
	var behind := boss.part_behind(part)
	said.emit("%s broken! The %s is open. Charge while it is down!" % [part.def.title, behind.def.title.to_lower()] if behind else "%s broken! It goes down." % part.def.title)


## When a regiment breaks, the other army takes heart, and the hero gains resolve. Against a giant only its parts count.
func _hearten(broken: Regiment) -> void:
	if boss or broken in _broken: return
	_broken.append(broken)
	if broken.hostile: powers.gain(def.rules.resolve_for_part)
	for r in foes_of(broken): if r.is_alive(): r.spirit.shock(-def.rules.cheer)


func _on_lost(r: Regiment, how: String) -> void:
	said.emit("%s: %s" % [r.def.title, how])
	_hearten(r)
	if r.def.aura_radius > 0.0 and r.def.leader_health <= 0.0: for other in friends_of(r): if other.obeys(): other.spirit.shock(def.rules.commander_shock)
	_look_for_the_end()


func _on_routed(r: Regiment) -> void:
	if r.hostile: said.emit("%s: they run!" % r.def.title)
	else: said.emit("%s: they run! Bring %s to rally them." % [r.def.title, def.hero.title if def.hero else "the standard"] if r.def.aura_radius <= 0.0 else "%s: the guard runs!" % r.def.title)
	for other in friends_of(r): if other != r and other.obeys() and other.middle.distance_to(r.middle) < def.rules.rout_radius: other.spirit.shock(def.rules.rout_shock)
	_hearten(r)
	_look_for_the_end()


## A hero down costs heart, and there are no more commands in this battle.
func _on_leader_fell(r: Regiment) -> void:
	said.emit("%s has fallen! No more commands." % r.def.title)
	effects.lamp(field.on_ground(r.middle, 6.0), 26.0, 1.2, Ramp.colour(r.def.cloth, 6))
	for other in friends_of(r): if other.obeys(): other.spirit.shock(def.rules.commander_shock)


## What the player sees of a command.
func show_power(p: PowerDef, at: Vector2, radius: float, prey: Regiment = null) -> void:
	if p.reach == PowerDef.Reach.GIANT:
		at = prey.middle if prey else boss.flat
		radius = 14.0
	if p.reach in [PowerDef.Reach.SHOOTERS, PowerDef.Reach.ARMY]: radius = 90.0
	_waves.append(Vector4(at.x, at.y, radius, clock.now))
	var foot := func() -> Vector2: return prey.middle if prey else boss.flat
	var top := func() -> Vector3: return field.on_ground(prey.middle, 3.0) if prey else boss.rig.emitter()
	if p.holds: effects.chain(foot, top, p.seconds)
	if p.blinds: effects.fog(top, p.seconds)
	if p.harm < 0.3: effects.dome(self, radius, p.seconds)


## The boss has reached the camp.
func lose_camp() -> void:
	if over: return
	why = "The camp is lost"
	effects.shake = 1.4
	effects.burst(def.camp, 9.0)
	effects.dust(def.camp, 12.0, 40)
	said.emit("It tramples your camp!")
	_finish(false)


func _pitch_camp() -> void:
	const TENTS: Array[Vector3] = [Vector3(0, 0, 0.2), Vector3(-7, 1, 1.1), Vector3(7, 2, -0.7), Vector3(-3.5, 5.5, 2.2), Vector3(4, 6, 0.6)]
	for t in TENTS: # x, z and how it is turned
		var tent := MeshInstance3D.new()
		tent.mesh = Machines.tent()
		tent.material_override = preload("res://art/prop.tres")
		(tent.material_override as ShaderMaterial).set_shader_parameter("ramps", load("res://art/ramps_%s.png" % def.land))
		add_child(tent)
		tent.position = field.on_ground(def.camp + Vector2(t.x, t.y))
		tent.rotation.y = t.z


## Lost when nobody of ours obeys any more, won when nobody of the enemy army does.
func _look_for_the_end() -> void:
	if regiments.all(func(r: Regiment) -> bool: return not r.obeys()): _finish(false)
	elif not enemies.is_empty() and enemies.all(func(r: Regiment) -> bool: return not r.obeys()): _finish(true)


func _finish(victory: bool) -> void:
	if over: return
	over = true
	won = victory
	if won and boss:
		var middle := boss.global_position + Vector3(0, 6, 0)
		for p in boss.parts: for b in p.blocks: if b.visible and not b.core_piece: effects.shed(b, middle, 14.0)
		effects.shake = 1.6
		effects.lamp(middle, 45.0, 1.4)
		effects.burst(boss.flat, 11.0)
	if won:
		for r in regiments:
			if r.obeys(): r.halt()
			elif r.is_alive(): r.rally()
	ended.emit(won)


func _show_marks() -> void:
	var areas := PackedVector4Array()
	var looks := PackedVector4Array()
	for mark in boss.telegraph().slice(0, 8) if boss else ([] as Array[Array]):
		var a: StrikeArea = mark[0]
		areas.append(Vector4(a.a.x, a.a.y, a.b.x, a.b.y))
		looks.append(Vector4(a.radius, mark[1], 1.0 if a.shape == BossAttackDef.Shape.CIRCLE else 2.0, 0.0))
	_waves = _waves.filter(func(w: Vector4) -> bool: return clock.now - w.w < 1.1)
	for w in _waves:
		if areas.size() >= 8: break
		areas.append(Vector4(w.x, w.y, w.x, w.y))
		looks.append(Vector4(w.z, (clock.now - w.w) / 1.1, 3.0, 0.0))
	while areas.size() < 8:
		areas.append(Vector4.ZERO)
		looks.append(Vector4.ZERO)
	field.show_marks(areas, looks)
