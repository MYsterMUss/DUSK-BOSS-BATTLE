extends CairnRig
## The lower jaw opens before the leap or spit. Its stones remain direct
## children of SHELL so the jaw still has one target on the ground.

var _jaw: Array[StoneBlock] = []
var _rest: Array[Transform3D] = []
var _open := 0.0


func _ready() -> void:
	for block: StoneBlock in body.get_node("SHELL").get_children():
		if block.name == &"Chin" or String(block.name).begins_with("Lower"):
			_jaw.append(block)
			_rest.append(block.transform)


func pose(dt: float) -> void:
	super.pose(dt)
	if boss.part(&"SHELL").is_broken(): return
	var windup := boss.state == Boss.State.WINDUP
	var target := boss.progress() if windup else 0.0
	_open = lerpf(_open, target, 1.0 - exp(-dt * (8.0 if windup else 22.0)))
	for i in _jaw.size():
		_jaw[i].transform = _rest[i].rotated(Vector3.RIGHT, _open * 0.24)


func emitter() -> Vector3:
	return core_lamp.global_position
