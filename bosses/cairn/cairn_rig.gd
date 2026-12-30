class_name CairnRig
extends BossRig
## A heap of stones without legs: it hops, and every landing shakes the ground.

@export var body: Node3D
@export var core_lamp: OmniLight3D

const HOP_SECONDS := 0.75

var _hop := 1.0
var _up := 0.0
var _lean := 0.0
var _roll := 0.0
var _clock := 0.0


func pose(dt: float) -> void:
	_clock += dt
	var t := boss.progress()
	var up := 0.0
	var lean := 0.0
	var roll := sin(_clock * 1.3) * 0.02
	var quick := 6.0
	if _hop < 1.0:
		_hop = minf(1.0, _hop + dt / HOP_SECONDS)
		if _hop >= 1.0 and boss.is_fighting(): boss.footfall(boss.flat)
	elif boss.state == Boss.State.ADVANCE and boss.speed > 0.5: _hop = 0.0
	match boss.state:
		Boss.State.WINDUP:
			if boss.attack.id == &"crush":
				up = 6.0 * sin(t * PI * 0.5) if t < 0.92 else 0.0
				quick = 30.0
			else: lean = -0.22 if t < 0.4 else 0.2
		Boss.State.STRIKE, Boss.State.RECOVER: lean = 0.08 * (1.0 - t)
		Boss.State.STAGGER, Boss.State.DEAD:
			up = -1.6
			lean = 0.3
			roll = 0.14 + sin(_clock * 9.0) * 0.01
			if boss.state == Boss.State.STAGGER and t > 0.86:
				lean = 0.0
				up = 0.0
	var ease_ := 1.0 - exp(-dt * quick)
	_up = lerpf(_up, up, ease_)
	_lean = lerpf(_lean, lean, ease_)
	_roll = lerpf(_roll, roll, ease_)
	body.position = Vector3(0.0, _up + sin(_hop * PI) * 2.4, 0.0)
	body.rotation = Vector3(_lean, 0.0, _roll)
	core_lamp.light_energy = 0.7 + (1.6 if boss.is_down() else 0.0) + sin(_clock * 6.0) * 0.1


func emitter() -> Vector3:
	return boss.global_position + Vector3(0, 13, 0)
