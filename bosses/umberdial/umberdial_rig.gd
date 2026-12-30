class_name UmberdialRig
extends BossRig
## A sundial on two stepped feet. The feet are planted and step in turn, so it never slides. The ring of hours turns slowly,
## and fast while the beam gathers. When it goes down, its feet sink into the earth and the dial stands on the ground like a setting sun.

@export var body: Node3D
@export var ring: Node3D
@export var foot_left: Node3D
@export var foot_right: Node3D
@export var weight_left: Node3D
@export var weight_right: Node3D
@export var plates: Node3D
@export var core_lamp: OmniLight3D

const HIP := 6.2 ## half the distance between the feet
const STEP_SECONDS := 0.85
const DOWN := 5.6

var _feet: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]
var _from: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]
var _to: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]
var _step: Array[float] = [1.0, 1.0]
var _lift: Array[float] = [0.0, 0.0]
var _homes: Array[Vector3] = []
var _sunk := 0.0
var _lean := 0.0
var _swing := 0.0
var _open := 0.0
var _clock := 0.0
var _placed := false


func _home(side: int) -> Vector2:
	return boss.flat + Vector2(cos(boss.yaw), -sin(boss.yaw)) * HIP * (1.0 if side else -1.0)


func pose(dt: float) -> void:
	_clock += dt
	if not _placed:
		_placed = true
		for side in 2:
			_feet[side] = _home(side)
			_to[side] = _feet[side]
		for plate: Node3D in plates.get_children(): _homes.append(plate.position)
	_walk(dt)

	var sunk := 0.0
	var lean := boss.speed * 0.012
	var swing := sin(_clock * 1.4) * 0.09 # 0 hangs down, below zero swings forward, -2.5 is above the dial
	var open := 0.0
	var quick := 4.0
	var t := boss.progress()
	match boss.state:
		Boss.State.WINDUP:
			match boss.attack.id:
				&"slam":
					swing = -2.5
					lean = -0.12
				&"stomp":
					lean = -0.10
					swing = -0.4
				&"beam":
					open = t
					lean = -0.05
		Boss.State.STRIKE, Boss.State.RECOVER:
			match boss.attack.id:
				&"slam":
					swing = -1.15
					lean = 0.28 * (1.0 - t if boss.state == Boss.State.RECOVER else 1.0)
					quick = 24.0
				&"stomp":
					lean = 0.05
					quick = 20.0
				&"beam": open = 1.0 if boss.state == Boss.State.STRIKE else 1.0 - t
		Boss.State.STAGGER, Boss.State.DEAD:
			sunk = DOWN
			lean = 0.16 + sin(_clock * 9.0) * 0.012
			swing = 0.25
			quick = 6.0
			if boss.state == Boss.State.STAGGER and t > 0.86: sunk = DOWN * (1.0 - t) / 0.14
	var ease := func(k: float) -> float: return 1.0 - exp(-dt * k)
	_sunk = lerpf(_sunk, sunk, ease.call(quick))
	_lean = lerpf(_lean, lean, ease.call(quick))
	_swing = lerpf(_swing, swing, ease.call(quick))
	_open = lerpf(_open, open, ease.call(5.0))

	var stomp := 0.0
	if boss.attack and boss.attack.id == &"stomp" and boss.state == Boss.State.WINDUP: stomp = sin(clampf(t * 1.02, 0.0, 1.0) * PI * 0.5) * 4.6 if t < 0.93 else 4.6 * (1.0 - t) / 0.07
	var feet: Array[Node3D] = [foot_left, foot_right]
	for side in 2:
		var up := _lift[side] + (stomp if side == 1 else 0.0)
		var at := boss.battle.field.on_ground(_feet[side])
		feet[side].global_position = Vector3(at.x, at.y + up - _sunk, at.z)
		feet[side].rotation = Vector3(-_lift[side] * 0.03, 0.0, 0.0)
	# the dial rolls away from the foot that is up, and makes room for it
	body.position = Vector3(0.0, (_lift[0] + _lift[1]) * 0.3 + stomp * 0.4 + sin(_clock * 1.5) * 0.12 - _sunk, 0.0)
	body.rotation = Vector3(_lean, 0.0, (_lift[1] - _lift[0]) * 0.03 + stomp * 0.045)
	if not boss.is_down() and boss.state != Boss.State.DEAD: ring.rotation.z -= dt * (0.08 + _open * 1.6)
	weight_left.rotation = Vector3(_swing, 0.0, -0.06 - _open * 0.4)
	weight_right.rotation = Vector3(_swing, 0.0, 0.06 + _open * 0.4)
	for k in _homes.size(): (plates.get_child(k) as Node3D).position = _homes[k] * Vector3(1.0 + _open * 0.3, 1.0 + _open * 0.3, 1.0)
	core_lamp.light_energy = 0.7 + _open * 1.6 + (1.4 if boss.is_down() else 0.0) + sin(_clock * 6.0) * 0.1


func emitter() -> Vector3:
	return core_lamp.global_position


func _walk(dt: float) -> void:
	for side in 2:
		if _step[side] < 1.0:
			_step[side] = minf(1.0, _step[side] + dt / STEP_SECONDS)
			_feet[side] = _from[side].lerp(_to[side], smoothstep(0.1, 0.9, _step[side]))
			_lift[side] = pow(sin(_step[side] * PI), 0.8) * 2.4
			if _step[side] >= 1.0:
				_lift[side] = 0.0
				if boss.is_fighting(): boss.footfall(_feet[side])
	if _step[0] < 1.0 or _step[1] < 1.0 or boss.is_down() or not boss.is_fighting(): return
	var far := [_feet[0].distance_to(_home(0)), _feet[1].distance_to(_home(1))]
	var side := 0 if far[0] > far[1] else 1
	if far[side] < 1.6 or far[side] < 3.0 and boss.speed > 0.5: return
	_from[side] = _feet[side]
	_to[side] = _home(side) + boss.forward() * boss.speed * STEP_SECONDS * 1.1
	_step[side] = 0.0
