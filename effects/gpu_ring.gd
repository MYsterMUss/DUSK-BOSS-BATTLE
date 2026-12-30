class_name GpuRing
extends MultiMeshInstance3D
## Many short-lived things that the graphics card moves by itself: arrows, smoke, sparks.
## Each is written once, as 16 numbers (4 pixels of a picture), and overwritten when the ring comes round.

@export var room := 1024

var _data := PackedFloat32Array()
var _image: Image
var _picture: ImageTexture
var _next := 0
var _changed := false


func _ready() -> void:
	_data.resize(room * 16)
	_image = Image.create_from_data(4, room, false, Image.FORMAT_RGBAF, _data.to_byte_array())
	_picture = ImageTexture.create_from_image(_image)
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.mesh = Cards.mesh()
	m.instance_count = room
	for i in room: m.set_instance_transform(i, Transform3D.IDENTITY)
	multimesh = m
	(material_override as ShaderMaterial).set_shader_parameter("things", _picture)


func write(a: Vector4, b: Vector4, c: Vector4, d := Vector4.ZERO) -> void:
	var o := _next * 16
	for k in 4:
		_data[o + k] = a[k]
		_data[o + 4 + k] = b[k]
		_data[o + 8 + k] = c[k]
		_data[o + 12 + k] = d[k]
	_next = (_next + 1) % room
	_changed = true


func _process(_delta: float) -> void:
	if not _changed: return
	_changed = false
	_image.set_data(4, room, false, Image.FORMAT_RGBAF, _data.to_byte_array())
	_picture.update(_image)
