extends BossRig

@onready var body: Node3D = $"../Body"
var rams: Array[StoneBlock] = []
var keep: Node3D


func _ready() -> void:
	var face := $"../Body/FACE"
	for x in range(-2, 3):
		block(face, Vector3(4.3*x, 1, 0), Vector3(4.1, 13 - abs(x), 4), Ramp.STONE, Vector3(-9,0,0)).carved = true
		block(face, Vector3(4.3*x, 8 - abs(x)*0.5, -1), Vector3(4.2, 1, 5), Ramp.GOLD)
		block(face, Vector3(4.3*x, 3, 1.75), Vector3(3.1, 0.65, 1), Ramp.FLESH)
	for side in [-1,1]:
		var ram := block(face, Vector3(6 * side,-3,2), Vector3(3, 3, 9), Ramp.GOLD)
		rams.append(ram)
		var tread := Node3D.new()
		$"../Body/SKIDS".add_child(tread)
		tread.position.x = side * 9.5
		for j in range(-3,4):
			block(tread, Vector3(0, 0, j*2.1), Vector3(4, 3, 2), Ramp.GOLD if j%2 == 0 else Ramp.STONE)
		block(tread,Vector3(0,2,0),Vector3(3.5,1.5,12),Ramp.FLESH)
		var battery := $"../Body/MORTARS"
		block(battery,Vector3(side * 6,-3,-2),Vector3(7, 7, 6)).carved = true
		for j in range(-1,2):
			var x: int = side*6 + j*2
			block(battery,Vector3(x,1,-2),Vector3(1.7, 5, 2),Ramp.GOLD,Vector3(21,0,0))
			block(battery,Vector3(x,3.55,-1),Vector3(1.3, 0.5, 1.4),Ramp.FLESH,Vector3(21,0,0))
		var kiln := $"../Body/CORE"
		block(kiln, Vector3(5*side,2,3),Vector3(3,11,7)).carved = true
		block(kiln, Vector3(3.4*side,2,0),Vector3(0.7,9,1.4),Ramp.GOLD)
	block($"../Body/CORE",Vector3(0,2,1),Vector3(6,9,5),Ramp.FLESH)
	for i in 4: block($"../Body/CORE", Vector3(0,-1+i*2,-1.8), Vector3(7,0.65,1))


func _build_keep(at: Vector3) -> void:
	keep = Node3D.new()
	boss.battle.add_child(keep)
	keep.position = at
	for side in [-1,1]:
		for i in 3:
			block(keep,Vector3(9*side,2+4*i,0),Vector3(7,4,7),Ramp.GOLD if i == 1 else Ramp.STONE)
		for j in [-1,1]:
			block(keep,Vector3(9*side+2.4*j,13,0),Vector3(2,2,7),Ramp.GOLD)
	block(keep,Vector3(0,8,0),Vector3(13,3,5),Ramp.GOLD)
	block(keep,Vector3(0,4,0),Vector3(12,8,2),Ramp.STONE)
	block(keep,Vector3(0,8,2.7),Vector3(3,3,1),Ramp.FLESH,Vector3(0,0,45))


func pose(dt: float) -> void:
	if not keep: _build_keep(boss.battle.field.on_ground(boss.KEEP))
	salvo($"../Body/MORTARS".global_position, 3)
	var sunk := 3.0 if boss.is_down() or boss.state == Boss.State.DEAD else 0.0
	body.position.y = move_toward(body.position.y, -sunk, dt * 9)
	var thrust := 0.0
	if boss.attack and boss.attack.id == &"ram":
		if boss.state == Boss.State.WINDUP: thrust = -2 * boss.progress()
		if boss.state == Boss.State.STRIKE: thrust = 9
	for ram in rams: ram.position.z = move_toward(ram.position.z, 2.0 + thrust, dt * 65.0)
