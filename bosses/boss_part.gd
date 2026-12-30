class_name BossPart
extends Target
## A part of a boss that can be aimed at and broken. Its blocks are the StoneBlock nodes below it.
## Has several limbs when its direct children are not blocks: two legs are one part.

signal hurt_by(power: float)
signal cracked
signal broke

enum Condition { INTACT, CRACKED, SHATTERED }

var def: BossPartDef
var boss: Boss
var hp := 0.0
var condition := Condition.INTACT
var posture := 0.0
var blocks: Array[StoneBlock] = []

var _limbs: Array[Node3D] = []


func setup(d: BossPartDef, b: Boss) -> void:
	def = d
	boss = b
	hp = def.hp
	posture = def.posture
	for node in find_children("*", "MeshInstance3D", true, false): if node is StoneBlock: blocks.append(node)
	for child in get_children(): if child is Node3D and not child is StoneBlock and not child is Light3D: _limbs.append(child)
	if _limbs.is_empty(): _limbs.append(self)


func title() -> String:
	return def.title


func advice() -> String:
	return def.advice


func share() -> float:
	return hp / def.hp


func is_broken() -> bool:
	return condition == Condition.SHATTERED


## Nothing covers it.
func is_open() -> bool:
	if is_broken(): return false
	var guard := boss.part(def.guarded_by)
	return guard == null or guard.is_broken()


## Swords and spears can touch it now.
func is_reachable() -> bool:
	return boss.is_low() and (def.melee == BossPartDef.Melee.ALWAYS or def.melee == BossPartDef.Melee.WHILE_STAGGERED and boss.is_down())


## How many times harm from there counts. high: it comes down from above and finds the gap behind a shield, at least half of it.
func side(from: Vector2, high := false) -> float:
	var way := (from - boss.flat).normalized().dot(boss.forward())
	if way < -0.5: return def.rear_harm
	if way < 0.25: return 1.0
	var guard := boss.part(def.front_guard)
	if guard and guard.is_broken(): return 1.0
	return maxf(def.front_harm, 0.5) if high else def.front_harm


func nearest_limb(from: Vector2) -> int:
	var best := 0
	for i in _limbs.size(): if foot(i).distance_to(from) < foot(best).distance_to(from): best = i
	return best


## The spot on the ground below a limb.
func foot(limb: int) -> Vector2:
	var p := _limbs[clampi(limb, 0, _limbs.size() - 1)].global_position
	return Vector2(p.x, p.z)


func foot_radius() -> float:
	return def.foot_radius


## A point on it to shoot at.
func aim(random: RandomNumberGenerator) -> Vector3:
	var standing := blocks.filter(func(b: StoneBlock) -> bool: return b.visible)
	if standing.is_empty(): return global_position
	var b: StoneBlock = standing[random.randi() % standing.size()]
	return b.global_transform * (Vector3(random.randf() - 0.5, random.randf() - 0.5, random.randf() - 0.5) * b.size * 0.8)


func limb_count() -> int:
	return _limbs.size()


## The middle of one limb, for its ring on the screen.
func heart(limb: int) -> Vector3:
	var sum := Vector3.ZERO
	var n := 0
	for b in blocks:
		if b.visible and (_limbs.size() == 1 or _limbs[limb].is_ancestor_of(b)):
			sum += b.global_position
			n += 1
	return sum / n if n else _limbs[limb].global_position


## What a blow of this power does to it now. The signs on the screen use the same sum.
func harm(power: float, piercing: float) -> float:
	var armor := def.armor * (def.cracked_armor if condition == Condition.CRACKED else 1.0)
	return power * (1.0 - armor / 100.0 * (1.0 - piercing)) * (boss.def.stagger_damage if boss.is_down() else 1.0)


## from_side: what side() says about the place the blow comes from.
func hurt(power: float, piercing: float, from_side := 1.0) -> void:
	if not is_open() or not boss.is_fighting(): return
	var before := share()
	hp = maxf(0.0, hp - harm(power * from_side * boss.exposure(), piercing))
	hurt_by.emit(power)
	for b in blocks: b.flash = maxf(b.flash, 0.35)
	for limit in def.stagger_at: if before > limit and share() <= limit and hp > 0.0: boss.stagger()
	if hp <= 0.0:
		condition = Condition.SHATTERED
		broke.emit()
	elif condition == Condition.INTACT and share() < def.cracked_at:
		condition = Condition.CRACKED
		cracked.emit()


func land(volley: Shots.Volley) -> void:
	if not is_broken(): hurt(volley.power, volley.piercing, volley.side)


## It struck braced soldiers, and the blow comes back.
func jolt(power: float, piercing: float) -> void:
	if is_broken() or not boss.is_fighting() or boss.is_down(): return
	posture -= power
	hurt(power, piercing)
	if def.posture <= 0.0 or posture > 0.0 or is_broken(): return
	posture = def.posture
	boss.lose_balance(self)


func recover(dt: float) -> void:
	posture = minf(def.posture, posture + def.posture_recover * dt)


## Called by the boss each frame.
func show_state(dt: float, glow: float, lit: bool) -> void:
	for b in blocks:
		if not b.visible: continue
		b.crack = 0.12 + (1.0 - share()) * 0.7
		b.glow = glow
		b.flash = maxf(0.0, b.flash - dt * 4.0)
		b.lit = 1.0 if lit else 0.0
		b.refresh()
