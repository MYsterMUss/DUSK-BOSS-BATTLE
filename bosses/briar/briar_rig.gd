extends MenhirRig
## The seed pods open as the root lash gathers. Their feet stay in place.

var _spread := 0.0


func pose(dt: float) -> void:
	super.pose(dt)
	if boss.part(&"WARDS").is_broken(): return
	var gather := boss.state == Boss.State.WINDUP and boss.attack.id == &"lash"
	_spread = lerpf(_spread, boss.progress() if gather else 0.0, 1.0 - exp(-dt * 6.0))
	for pod: Node3D in wards.get_children():
		for husk: StoneBlock in pod.get_children():
			if husk.glows: continue
			var away := Vector3(husk.position.x, 0, husk.position.z).normalized()
			husk.quaternion = Quaternion(Vector3.UP.cross(away), _spread * 0.85 + (0.38 if away.x != 0.0 else 0.0))
