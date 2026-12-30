extends BossRig

@onready var body: Node3D = $"../Body"
var wheels: Array[Node3D] = []
var altitude := 20.0


func _ready() -> void:
	for side in [-1, 1]:
		var wing := body.get_node("PORT" if side < 0 else "STARBOARD") as BossPart
		block(wing, Vector3.ZERO, Vector3(13, 2.6, 4), Ramp.STONE, Vector3(0, 0, side * 14))
		block(wing, Vector3(0, 1.65, 0), Vector3(14, 0.6, 4.3), Ramp.GOLD, Vector3(0, 0, side * 14))
		block(wing, Vector3(0, 0, 2.2), Vector3(3, 3, 1.8), Ramp.FLESH, Vector3(0, 0, 45))
		for i in 6:
			var base := Vector3(side * (i * 2.3 - 3), i * 0.9, -5)
			block(wing, base, Vector3(1.9, 2, 9 - 0.7 * i), Ramp.STONE, Vector3(15, -side * 24, 0)).carved = true
			block(wing, base + Vector3(1.6 * side, 1.5, -3.7 + 0.3 * i), Vector3(1.5, 1.6, 2), Ramp.GOLD, Vector3(15, -side * 24, 0))
		var claw := Node3D.new()
		$"../Body/TALONS".add_child(claw)
		claw.position.x = side * 6.5
		block(claw, Vector3.ZERO, Vector3(2, 6, 2), Ramp.STONE, Vector3(-15, 0, side * 20))
		block(claw, Vector3(-side, -3, 1), Vector3(1.7, 2, 4), Ramp.FLESH, Vector3(22, 0, 0))
	var mount := Node3D.new()
	$"../Body/GYROS".add_child(mount)
	for j in 2:
		var wheel := Node3D.new()
		mount.add_child(wheel)
		wheels.append(wheel)
		var radius := 8.2 - 2.1 * j
		for i in 24:
			var angle := TAU * i / 24
			var point := Vector3(cos(angle), sin(angle), 0) * radius
			block(wheel, point, Vector3(1.15, radius * 0.26, 1.3), Ramp.FLESH if i % 6 == 0 else Ramp.GOLD, Vector3(0, 0, rad_to_deg(angle)))
	var core := $"../Body/CORE"
	block(core, Vector3(0, 2, 0), Vector3(4.6, 4.6, 4.6), Ramp.FLESH, Vector3(35, 0, 45))
	for i in 4:
		var angle := TAU * i / 4
		block(core, Vector3(cos(angle) * 2.9, 3, sin(angle) * 2.9), Vector3(1.2, 5, 1.2), Ramp.STONE, Vector3(0, 0, 0))
	block(core, Vector3(0, -1.8, 0), Vector3(2.6, 2.6, 2.6), Ramp.GOLD, Vector3(35, 0, 45))


func pose(dt: float) -> void:
	salvo(body.global_position, 5)
	var t := boss.battle.clock.now
	var fall := boss.state == Boss.State.WINDUP and boss.attack.id == &"crash"
	var low := boss.is_down() or boss.state == Boss.State.DEAD
	if fall: altitude = lerpf(20, 4.5, pow(boss.progress(), 2))
	elif low: altitude = 4.5
	else: altitude = move_toward(altitude, 13 if boss.phase == 3 else 20, dt * 7)
	body.position.y = altitude + (0.0 if low else sin(t * 2.2) * 0.65)
	body.rotation.z = 0.0 if low else sin(t * 1.6) * 0.08
	$"../Body/PORT".rotation.z = -sin(t * 2.5) * 0.19
	$"../Body/STARBOARD".rotation.z = sin(t * 2.5) * 0.19
	wheels[0].rotation = Vector3(-0.4, t * 0.55, t)
	wheels[1].rotation = Vector3(t * 0.83, 0.45, -t)
	var diving := boss.state == Boss.State.WINDUP and boss.attack.id == &"talons"
	$"../Body/TALONS".position.y = -4 - (boss.progress() * (altitude - 8) if diving else 0.0)
