@tool
class_name StoneBlock
extends MeshInstance3D
## One rough block. Set its size in the inspector; the editor shows it at once.

@export var size := Vector3(2, 2, 2): set = set_size
## Which shape the seed gives it, and its pattern. 0 is a clean plank.
@export_range(0, 60) var look := 1: set = set_look
@export var glows := false: set = set_glows
@export var carved := false: set = set_carved
## Stays when its part breaks: what the armour was hiding.
@export var core_piece := false

var brass := false
var crack := 0.12
var glow := 0.0
var flash := 0.0
var lit := 0.0


func _ready() -> void:
	_build()


func set_size(s: Vector3) -> void:
	size = s
	_build()


func set_look(n: int) -> void:
	look = n
	_build()


func set_glows(on: bool) -> void:
	glows = on
	refresh()


func set_carved(on: bool) -> void:
	carved = on
	refresh()


func _build() -> void:
	if not is_inside_tree(): return
	mesh = Cards.block(size, look)
	refresh()


func refresh() -> void:
	if not is_inside_tree(): return
	set_instance_shader_parameter(&"look", Vector4(Ramp.FLESH if glows else Ramp.GOLD if brass else Ramp.STONE, fmod(look * 0.377, 1.0), crack, glow))
	set_instance_shader_parameter(&"state", Vector4(1.0 if carved else 0.0, lit, flash, 0.0))


## Distance along a line to this block, or -1. Works while the game is paused and needs no physics.
func hit_by(from: Vector3, direction: Vector3) -> float:
	var back := global_transform.affine_inverse()
	var local: Variant = AABB(-size * 0.5, size).intersects_ray(back * from, back.basis * direction)
	return -1.0 if local == null else from.distance_to(global_transform * (local as Vector3))
