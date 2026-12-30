class_name BastionRig
extends BossRig
## A gate on two stone skids. It grinds forward in jerks, one skid after the other.

@export var body: Node3D
@export var skids: Node3D
@export var kiln_lamp: OmniLight3D

const JERK := 1.1 ## seconds from one push to the next

var _push := 0.0
var _lean := 0.0
var _sunk := 0.0
var _hot := 0.0
var _clock := 0.0


func pose(dt: float) -> void:
	_clock += dt
	var t := boss.progress()
	var lean := 0.0
	var sunk := 0.0
	var hot := 0.4
	var quick := 5.0
	var moves := boss.speed > 0.2 and boss.state == Boss.State.ADVANCE
	if moves:
		_push += dt / JERK
		if _push >= 1.0:
			_push -= 1.0
			boss.footfall(boss.flat + boss.forward() * 5.0)
	match boss.state:
		Boss.State.WINDUP:
			if boss.attack.id == &"ram": lean = -0.10 * t
			elif boss.attack.id == &"vent": hot = 0.4 + t * 2.0
		Boss.State.STRIKE:
			if boss.attack.id == &"ram":
				lean = 0.08
				quick = 14.0
			elif boss.attack.id == &"vent": hot = 3.5
		Boss.State.STAGGER, Boss.State.DEAD:
			sunk = 1.5
			lean = 0.12
			hot = 1.8
			if boss.state == Boss.State.STAGGER and t > 0.88:
				sunk = 0.0
				lean = 0.0
	var ease_ := 1.0 - exp(-dt * quick)
	_lean = lerpf(_lean, lean, ease_)
	_sunk = lerpf(_sunk, sunk, ease_)
	_hot = lerpf(_hot, hot, 1.0 - exp(-dt * 6.0))
	var jerk := sin(_push * PI) if moves else 0.0
	var shiver := sin(_clock * 32.0) * 0.05 if boss.state == Boss.State.STRIKE or boss.is_pinned and moves else 0.0
	body.position = Vector3(shiver, jerk * 0.22 - _sunk, 0.0)
	body.rotation = Vector3(_lean + jerk * 0.012, 0.0, sin(_push * TAU) * 0.012 if moves else 0.0)
	for k in 2: (skids.get_child(k) as Node3D).position.y = maxf(0.0, sin(_push * TAU + k * PI)) * 0.5 * float(moves) - _sunk * 0.7
	kiln_lamp.light_energy = 0.6 + _hot + sin(_clock * 11.0) * 0.12


## The mortars on its roof.
func emitter() -> Vector3:
	return boss.global_position + Vector3(0, 19, 0)
