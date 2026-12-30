class_name MenhirRig
extends BossRig
## A standing stone that floats a little above the ground, with a stone on each side that shields it.

@export var body: Node3D
@export var wards: Node3D
@export var core_lamp: OmniLight3D

var _up := 1.0
var _lean := 0.0
var _hot := 0.0
var _clock := 0.0


func pose(dt: float) -> void:
	_clock += dt
	var t := boss.progress()
	var up := 1.2
	var lean := boss.speed * 0.03
	var hot := 0.0
	var quick := 3.5
	match boss.state:
		Boss.State.WAIT: up = 0.0
		Boss.State.WINDUP:
			hot = t
			if boss.attack.id == &"pulse":
				up = 5.0 * t if t < 0.93 else 0.0
				quick = 20.0
			else: lean = -0.10
		Boss.State.STRIKE:
			hot = 1.0
			lean = 0.10
		Boss.State.STAGGER, Boss.State.DEAD:
			up = -1.0
			lean = 0.42 if t < 0.86 or boss.state == Boss.State.DEAD else 0.0
			quick = 6.0
	var ease_ := 1.0 - exp(-dt * quick)
	_up = lerpf(_up, up, ease_)
	_lean = lerpf(_lean, lean, ease_)
	_hot = lerpf(_hot, hot, 1.0 - exp(-dt * 5.0))
	body.position = Vector3(0.0, _up + sin(_clock * 1.2) * 0.25 * float(not boss.is_down()), 0.0)
	body.rotation = Vector3(_lean, 0.0, sin(_clock * 0.9) * 0.015)
	for k in 2:
		var ward: Node3D = wards.get_child(k)
		ward.position.y = maxf(-1.0, _up * 0.6) + sin(_clock * 1.6 + k * PI) * 0.4
		ward.rotation.y = _clock * 0.3 * (1.0 if k else -1.0)
	core_lamp.light_energy = 0.8 + _hot * 1.8 + (1.4 if boss.is_down() else 0.0) + sin(_clock * 6.0) * 0.1


func emitter() -> Vector3:
	return core_lamp.global_position
