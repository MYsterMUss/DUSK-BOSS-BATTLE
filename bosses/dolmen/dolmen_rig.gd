class_name DolmenRig
extends BossRig
## A stone table on four legs. The legs stay planted and step in turn, except in a charge, when all of them run.

@export var body: Node3D
@export var legs: Array[Node3D]
@export var core_lamp: OmniLight3D

const STEP_SECONDS := 0.5
const DOWN := 4.4

var _homes: Array[Vector2] = []
var _feet: Array[Vector2] = []
var _from: Array[Vector2] = []
var _step: Array[float] = []
var _sunk := 0.0
var _lean := 0.0
var _clock := 0.0


func _home(k: int) -> Vector2:
	return boss.flat + _homes[k].rotated(-boss.yaw)


func pose(dt: float) -> void:
	_clock += dt
	if _homes.is_empty():
		for leg in legs: _homes.append(Vector2(leg.position.x, leg.position.z))
		for k in legs.size():
			_feet.append(_home(k))
			_from.append(_home(k))
			_step.append(1.0)
	var t := boss.progress()
	var runs := boss.state == Boss.State.STRIKE and boss.attack.charges
	var sunk := 0.0
	var lean := boss.speed * 0.01
	var quick := 6.0
	match boss.state:
		Boss.State.WINDUP:
			if boss.attack.id == &"charge": lean = 0.10 + sin(_clock * 30.0) * 0.01
			elif boss.attack.id == &"stomp":
				lean = -0.30 if t < 0.92 else 0.05
				quick = 9.0 if t < 0.92 else 30.0
			else: sunk = 1.2 * absf(sin(_clock * 14.0))
		Boss.State.STRIKE: lean = 0.12 if runs else 0.05
		Boss.State.STAGGER, Boss.State.DEAD:
			sunk = DOWN * (1.0 if t < 0.86 or boss.state == Boss.State.DEAD else 0.0)
			lean = 0.10
	var ease_ := 1.0 - exp(-dt * quick)
	_sunk = lerpf(_sunk, sunk, ease_)
	_lean = lerpf(_lean, lean, ease_)
	for k in legs.size():
		var lift := 0.0
		if runs:
			_feet[k] = _home(k)
			_step[k] = 1.0
			lift = maxf(0.0, sin(_clock * 17.0 + (0.0 if k in [0, 3] else PI))) * 1.8
		elif _step[k] < 1.0:
			_step[k] = minf(1.0, _step[k] + dt / STEP_SECONDS)
			_feet[k] = _from[k].lerp(_home(k), smoothstep(0.1, 0.9, _step[k]))
			lift = sin(_step[k] * PI) * 1.7
			if _step[k] >= 1.0 and boss.is_fighting(): boss.footfall(_feet[k])
		if boss.state == Boss.State.WINDUP and boss.attack.id == &"stomp" and k < 2: lift += maxf(0.0, -_lean) * 14.0
		var at := boss.battle.field.on_ground(_feet[k])
		legs[k].global_position = Vector3(at.x, at.y + lift - _sunk, at.z)
	if not runs: _choose_step()
	body.position = Vector3(0.0, -_sunk + sin(_clock * 1.5) * 0.08 + maxf(0.0, -_lean) * 5.0, 0.0)
	body.rotation = Vector3(_lean, 0.0, sin(_clock * 17.0) * 0.03 if runs else 0.0)
	core_lamp.light_energy = 0.7 + (1.6 if boss.is_down() else 0.0) + sin(_clock * 6.0) * 0.1


## At most two legs are in the air, and the one that lags most goes first.
func _choose_step() -> void:
	if boss.is_down() or not boss.is_fighting() or _step.count(1.0) < 3: return
	var worst := -1
	for k in legs.size():
		if _step[k] < 1.0: continue
		if worst < 0 or _feet[k].distance_to(_home(k)) > _feet[worst].distance_to(_home(worst)): worst = k
	if worst < 0 or _feet[worst].distance_to(_home(worst)) < 1.3: return
	_from[worst] = _feet[worst]
	_step[worst] = 0.0


func emitter() -> Vector3:
	return core_lamp.global_position
