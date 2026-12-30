class_name BossRig
extends Node
## Moves the body of one kind of boss. The rules live in Boss; a rig only shows them.
## Every new boss brings its own rig, which reads boss.state, boss.attack and boss.progress().

var boss: Boss
var _salvo: Array[StoneBlock] = []


## Called every tick, after the rules.
func pose(_dt: float) -> void:
	pass


## Where the beam comes from.
func emitter() -> Vector3:
	return boss.global_position + Vector3(0, 8, 0)


## Procedural rigs use the same meshing, picking, flash and debris as authored blocks.
func block(parent: Node3D, at: Vector3, size: Vector3, row := Ramp.STONE, tilt := Vector3.ZERO) -> StoneBlock:
	var stone := StoneBlock.new()
	stone.position = at
	stone.rotation_degrees = tilt
	stone.size = size
	stone.look = 1 + parent.get_child_count() % 53
	stone.glows = row == Ramp.FLESH
	stone.brass = row == Ramp.GOLD
	stone.material_override = preload("res://art/stone.tres")
	parent.add_child(stone)
	return stone


## The arc terminates inside the locked warning. Damage stays in Boss._impact.
func salvo(source: Vector3, count: int) -> void:
	var firing := boss.state == Boss.State.WINDUP and boss.attack.projectile
	if not firing:
		for piece in _salvo: piece.hide()
		return
	while _salvo.size() < count:
		_salvo.append(block(boss, Vector3.ZERO, Vector3(0.8, 1.9, 0.8), Ramp.FLESH))
	var t := boss.progress()
	for i in count:
		var piece := _salvo[i]
		var aim := boss.area.centre() + Vector2.from_angle(i * TAU / count) * boss.area.radius * 0.55
		var end := boss.battle.field.on_ground(aim, 0.6)
		piece.show()
		piece.global_position = source.lerp(end, t) + Vector3.UP * (t * (1 - t) * 41.0)
		piece.rotation.x = t * TAU + i
