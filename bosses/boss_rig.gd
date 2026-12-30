class_name BossRig
extends Node
## Moves the body of one kind of boss. The rules live in Boss; a rig only shows them.
## Every new boss brings its own rig, which reads boss.state, boss.attack and boss.progress().

var boss: Boss


## Called every tick, after the rules.
func pose(_dt: float) -> void:
	pass


## Where the beam comes from.
func emitter() -> Vector3:
	return boss.global_position + Vector3(0, 8, 0)
