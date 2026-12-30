class_name RegimentPlacement
extends Resource
## Where a regiment stands when the battle opens.

@export var def: RegimentDef
## x and z on the field: the middle of the front rank.
@export var at := Vector2.ZERO
## Soldiers in the front rank. 0: as the formation likes it.
@export var files := 0
