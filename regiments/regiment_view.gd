class_name RegimentView
extends Node3D
## Shows one regiment. The soldiers are one MultiMesh. It only sends their numbers to the graphics card when they changed.

@onready var people: MultiMeshInstance3D = $People
@onready var machines: MultiMeshInstance3D = $Machines
@onready var banner: Node3D = $Banner
@onready var _cloth: StandardMaterial3D = $Banner/Cloth.material_override

var _def: RegimentDef
var _soldiers: Soldiers
var _image: Image
var _picture: ImageTexture
var _materials: Array[ShaderMaterial] = []
var _pace := 0.0
var _routs := false
## Row on the ramps for the flag.
var _flag := 0


func setup(def: RegimentDef, soldiers: Soldiers, field: Battlefield, land: String, to_sun: Vector3, flag: int) -> void:
	_def = def
	_flag = flag
	_soldiers = soldiers
	_image = Image.create_from_data(3, soldiers.count, false, Image.FORMAT_RGBAF, soldiers.data.to_byte_array())
	_picture = ImageTexture.create_from_image(_image)
	people.multimesh = _copies(Cards.mesh(), soldiers.count * maxi(def.crew, 1))
	_materials.append(_own_material(people))
	if def.leader_health > 0.0: _add_hero()
	machines.visible = def.crew > 0
	if def.crew > 0:
		machines.multimesh = _copies(Machines.trebuchet() if def.role == RegimentDef.Role.ARC_ARTILLERY else Machines.ballista(), soldiers.count)
		_materials.append(_own_material(machines))
	for m in _materials:
		m.set_shader_parameter("ramps", load("res://art/ramps_%s.png" % land))
		m.set_shader_parameter("heights", field.height_picture)
		m.set_shader_parameter("soldiers", _picture)
	_tell("row", float(def.sprite_row))
	if def.leader_health > 0.0: _materials[1].set_shader_parameter("row", float(def.leader_picture))
	_tell("cloth", float(def.cloth))
	_tell("crew", def.crew)
	_tell("reload", def.reload_seconds)
	_tell("to_sun", to_sun)
	show_pace(def.move_speed)
	_cloth.albedo_color = Ramp.colour(_flag, 4)
	if def.aura_radius > 0.0: banner.scale = Vector3.ONE * 1.5 # the standard of the army


## The hero is the first soldier of the same numbers, drawn from a larger sheet.
func _add_hero() -> void:
	var hero := MultiMeshInstance3D.new()
	hero.material_override = people.material_override
	hero.custom_aabb = people.custom_aabb
	hero.multimesh = _copies(Cards.mesh(), 1)
	add_child(hero)
	_materials.append(_own_material(hero))
	_materials[0].set_shader_parameter("hides_first", true)
	_materials[1].set_shader_parameter("sheet", load("res://art/hero_sprites.png"))
	_materials[1].set_shader_parameter("cell_size", 32.0)


## Each regiment has its own numbers, so it needs a material of its own.
func _own_material(node: MultiMeshInstance3D) -> ShaderMaterial:
	node.material_override = node.material_override.duplicate()
	return node.material_override


func _copies(mesh: Mesh, n: int) -> MultiMesh:
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.mesh = mesh
	m.instance_count = n
	for i in n: m.set_instance_transform(i, Transform3D.IDENTITY)
	return m


func _tell(name_: String, value: Variant) -> void:
	for m in _materials: m.set_shader_parameter(name_, value)


func refresh() -> void:
	if _routs: _cloth.albedo_color = Color.WHITE if fmod(Time.get_ticks_msec() / 1000.0, 0.5) < 0.3 else Ramp.colour(_flag, 4)
	if not _soldiers.changed: return
	_soldiers.changed = false
	_image.set_data(3, _soldiers.count, false, Image.FORMAT_RGBAF, _soldiers.data.to_byte_array())
	_picture.update(_image)


func show_banner(at: Vector3, on: bool) -> void:
	banner.visible = on
	banner.position = at


func show_fight(at: Vector2, reach: float, on: bool) -> void:
	_tell("fight", Vector4(at.x, at.y, reach, 1.0 if on else 0.0))


## How fast their legs go.
func show_pace(pace: float) -> void:
	if is_equal_approx(pace, _pace): return
	_pace = pace
	_tell("speed", pace)


## A white flag flashes while the regiment runs.
func show_rout(on: bool) -> void:
	_routs = on
	_cloth.albedo_color = Ramp.colour(_flag, 4)


func show_volley(now: float) -> void:
	_tell("volley", now)


func show_outline(colour: Color) -> void:
	_tell("outline", colour)
