class_name OrreryRig
extends BossRig
## Rings around a prism, on two wings of stone. The only boss in the air: how high it hangs shows whether swords can reach it.

@export var body: Node3D
@export var ring_wide: Node3D
@export var ring_small: Node3D
@export var wings: Node3D
@export var core_lamp: OmniLight3D

const LOW := 7.2 ## the claws just touch the ground
const DOWN := 4.4

var _up := 16.0
var _lean := 0.0
var _roll := 0.0
var _spin := 1.0
var _clock := 0.0
var _placed := false


func pose(dt: float) -> void:
	if not _placed:
		_placed = true
		_up = boss.def.altitude
	_clock += dt
	var t := boss.progress()
	var up := boss.def.altitude + sin(_clock * 0.9) * 0.7
	var lean := boss.speed * 0.035
	var roll := sin(_clock * 0.7) * 0.05
	var spin := 1.0
	var quick := 2.0
	if boss.is_low() and boss.is_fighting(): up = LOW + sin(_clock * 1.3) * 0.3
	match boss.state:
		Boss.State.WINDUP:
			spin = 1.0 + t * 3.0
			match boss.attack.id:
				&"dive":
					up = boss.def.altitude + 3.0 if t < 0.72 else LOW
					lean = 0.35
					quick = 3.0 if t < 0.72 else 14.0
				&"gust": lean = -0.35
				&"whirl":
					spin = 1.0 + t * 9.0
		Boss.State.STRIKE:
			spin = 6.0
			if boss.attack.id == &"gust":
				lean = 0.25
				quick = 12.0
		Boss.State.STAGGER, Boss.State.DEAD:
			spin = 0.15
			up = DOWN
			roll = 0.24
			lean = 0.12
			quick = 4.2 # it takes about as long as BossDef.fall_seconds
			if boss.state == Boss.State.STAGGER and t > 0.88: roll = 0.0
	var ease_ := 1.0 - exp(-dt * quick)
	_up = lerpf(_up, up, ease_)
	_lean = lerpf(_lean, lean, ease_)
	_roll = lerpf(_roll, roll, ease_)
	_spin = lerpf(_spin, spin, 1.0 - exp(-dt * 3.0))
	body.position = Vector3(0.0, _up, 0.0)
	body.rotation = Vector3(_lean, 0.0, _roll)
	ring_wide.rotate_object_local(Vector3.UP, _spin * dt * 0.8)
	ring_wide.rotate(Vector3.UP, _spin * dt * 0.35)
	ring_small.rotate_object_local(Vector3.UP, -_spin * dt * 1.3)
	ring_small.rotate(Vector3.RIGHT, _spin * dt * 0.5)
	var beat := sin(_clock * (3.4 if boss.state == Boss.State.STAGGER else 1.9)) * (0.04 if boss.is_down() else 0.16)
	for k in 2: (wings.get_child(k) as Node3D).rotation.z = beat * (-1.0 if k == 0 else 1.0)
	core_lamp.light_energy = 0.8 + (1.6 if boss.is_down() else 0.0) + sin(_clock * 6.0) * 0.1


func emitter() -> Vector3:
	return core_lamp.global_position
