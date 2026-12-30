class_name Battlefield
extends Node3D
## The land of one battle: height, river, paths and plants, all from a seed.
## Milestone 3 adds zones for high ground, woods and fords. They read the same map.

const LAND := 320.0 ## how wide the land is
const PLAY := 88.0 ## soldiers and boss stay within this distance of the middle, along x and z
const MAP := 256
const WATER_LEVEL := -0.7

@onready var ground: MeshInstance3D = $Ground
@onready var trees: MultiMeshInstance3D = $Trees
@onready var grass: MultiMeshInstance3D = $Grass

## Both read by the shaders, too.
var height_picture: ImageTexture
var map_picture: ImageTexture

var _heights := PackedFloat32Array()
var _shore := PackedFloat32Array()
var _paths := PackedFloat32Array()
var _tree_at := PackedVector2Array()

static var _noise := PackedByteArray()


## The same picture and the same reading as noise() in ramp.gdshaderinc. channel 0 and 1: soft blobs, 2: grain, 3: cracks.
static func noise(u: float, v: float, channel := 0) -> float:
	if _noise.is_empty(): _noise = (load("res://art/noise.png") as Texture2D).get_image().get_data()
	var x := u * 256.0 - 0.5
	var y := v * 256.0 - 0.5
	var i := floori(x)
	var j := floori(y)
	var fx := x - i
	var a := _noise[(((j & 255) << 8) + (i & 255)) * 4 + channel]
	var b := _noise[(((j & 255) << 8) + ((i + 1) & 255)) * 4 + channel]
	var c := _noise[((((j + 1) & 255) << 8) + (i & 255)) * 4 + channel]
	var d := _noise[((((j + 1) & 255) << 8) + ((i + 1) & 255)) * 4 + channel]
	return lerpf(lerpf(a, b, fx), lerpf(c, d, fx), y - j) / 255.0


func build(field_seed: int, land: String) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = field_seed
	_make_paths(random)
	_make_shape(random)
	var ramps: Texture2D = load("res://art/ramps_%s.png" % land)
	var material: ShaderMaterial = ground.material_override
	material.set_shader_parameter("ramps", ramps)
	material.set_shader_parameter("heights", height_picture)
	material.set_shader_parameter("land_map", map_picture)
	material.set_shader_parameter("ripples", 1.0 if land == "dunes" else 0.0)
	for m: MultiMeshInstance3D in [trees, grass]: (m.material_override as ShaderMaterial).set_shader_parameter("ramps", ramps)
	_plant(random)


## Height of the ground at x, z.
func height(p: Vector2) -> float:
	return maxf(_read(_heights, p), WATER_LEVEL - 0.6) # who wades sinks to the hips


## Below zero is water, above zero is the distance to the shore.
func shore(p: Vector2) -> float:
	return _read(_shore, p)


func on_ground(p: Vector2, above := 0.0) -> Vector3:
	return Vector3(p.x, height(p) + above, p.y)


func inside(p: Vector2) -> Vector2:
	return p.clamp(Vector2(-PLAY, -PLAY), Vector2(PLAY, PLAY))


## Where a line from the camera meets the ground.
func meet(from: Vector3, direction: Vector3) -> Vector2:
	var level := 0.0
	var p := Vector2.ZERO
	for step in 4:
		var t := (level - from.y) / minf(direction.y, -0.001)
		p = Vector2(from.x + direction.x * t, from.z + direction.z * t)
		level = height(p)
	return p


## Trees on this ground are gone for good.
func fell(at: Vector2, radius: float, effects: Effects) -> void:
	for i in _tree_at.size():
		if absf(_tree_at[i].x - at.x) > radius or _tree_at[i].distance_to(at) > radius: continue
		trees.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3(0, -50, 0)))
		for k in 9: effects.puff(on_ground(_tree_at[i], 2.0 + k * 0.6), Vector3(randf() - 0.5, 0.6, randf() - 0.5) * 9.0, 0.7, 0.9, Ramp.LEAF, 16.0)
		_tree_at[i] = Vector2.INF


func show_marks(areas: PackedVector4Array, looks: PackedVector4Array) -> void:
	var material: ShaderMaterial = ground.material_override
	material.set_shader_parameter("mark_area", areas)
	material.set_shader_parameter("mark_look", looks)


func _place(i: int, j: int) -> Vector2:
	return Vector2((i + 0.5) / MAP - 0.5, (j + 0.5) / MAP - 0.5) * LAND


func _read(from: PackedFloat32Array, p: Vector2) -> float:
	var x := clampf((p.x / LAND + 0.5) * MAP - 0.5, 0.0, MAP - 1.001)
	var y := clampf((p.y / LAND + 0.5) * MAP - 0.5, 0.0, MAP - 1.001)
	var i := int(x)
	var j := int(y)
	var k := j * MAP + i
	return lerpf(lerpf(from[k], from[k + 1], x - i), lerpf(from[k + MAP], from[k + MAP + 1], x - i), y - j)


func _make_paths(random: RandomNumberGenerator) -> void:
	_paths.resize(MAP * MAP)
	_paths.fill(8.0)
	for n in 5:
		var at := Vector2((n - 2) * 12 + random.randf() * 6, 110)
		var heading := -PI / 2 + (n - 2) * 0.28
		for step in 130:
			heading += (random.randf() - 0.5) * 0.8 + (-PI / 2 + (n - 2) * 0.2 - heading) * 0.06
			at += Vector2.from_angle(heading) * 2.0
			if noise(at.x / 40.0 + n * 0.3, at.y / 40.0) > 0.28: _stamp(at, 0.6 + random.randf() * 0.8) # it fades and starts again
	for n in 40:
		var at := Vector2(random.randf() - 0.5, random.randf() - 0.5) * 240
		var size := 0.8 + random.randf() * 2.2
		for k in 4: _stamp(at + Vector2((random.randf() - 0.5) * size * 3, (random.randf() - 0.5) * size * 2), size * (0.4 + random.randf() * 0.6))


func _stamp(at: Vector2, radius: float) -> void:
	var cell := LAND / MAP
	var reach := radius + 5.0
	var low := ((at - Vector2(reach, reach)) / LAND + Vector2(0.5, 0.5)) * MAP
	var high := ((at + Vector2(reach, reach)) / LAND + Vector2(0.5, 0.5)) * MAP
	for j in range(maxi(0, int(low.y)), mini(MAP, int(high.y) + 1)):
		for i in range(maxi(0, int(low.x)), mini(MAP, int(high.x) + 1)):
			var d := Vector2((i + 0.5) * cell - LAND * 0.5, (j + 0.5) * cell - LAND * 0.5).distance_to(at) - radius
			if d < _paths[j * MAP + i]: _paths[j * MAP + i] = d


func _make_shape(random: RandomNumberGenerator) -> void:
	_heights.resize(MAP * MAP)
	_shore.resize(MAP * MAP)
	var turn := (0.24 + random.randf() * 0.2) * (-1.0 if random.randf() < 0.5 else 1.0)
	var c := cos(turn)
	var s := sin(turn)
	var bend := random.randf() * 6.0
	var red_green := PackedFloat32Array()
	red_green.resize(MAP * MAP * 2)
	for j in MAP:
		for i in MAP:
			var p := _place(i, j)
			var k := j * MAP + i
			var along := p.x * c + (p.y + 78.0) * s
			var across := -p.x * s + (p.y + 78.0) * c
			var d := absf(across - sin(along * 0.035 + bend) * 6.0 - sin(along * 0.081) * 2.0) - 8.0 - sin(along * 0.05 + bend * 2.0) * 2.0
			d += (noise(p.x / 60.0, p.y / 60.0, 1) - 0.5) * 2.5
			_shore[k] = d
			var hills := (noise(p.x / 210.0, p.y / 210.0) - 0.5) * (0.6 + 6.0 * smoothstep(60.0, 140.0, p.length()))
			_heights[k] = hills * smoothstep(0.0, 14.0, d) - 1.9 * smoothstep(0.6, -3.5, d) + 0.12
			red_green[k * 2] = d
			red_green[k * 2 + 1] = _paths[k]
	# the ground is drawn up to the water, feet go below it
	var drawn := _heights.duplicate()
	for k in drawn.size(): drawn[k] = maxf(drawn[k], WATER_LEVEL)
	height_picture = _picture(drawn, Image.FORMAT_RF, Image.FORMAT_RH)
	map_picture = _picture(red_green, Image.FORMAT_RGF, Image.FORMAT_RGH)


func _picture(numbers: PackedFloat32Array, format: Image.Format, small: Image.Format) -> ImageTexture:
	var image := Image.create_from_data(MAP, MAP, false, format, numbers.to_byte_array())
	image.convert(small)
	return ImageTexture.create_from_image(image)


func _plant(random: RandomNumberGenerator) -> void:
	var stands: Array[Transform3D] = []
	var cells: Array[Color] = []
	const SPREAD := 3.6
	var z := -156.0
	while z < 120.0:
		var x := -130.0
		while x < 130.0:
			x += SPREAD
			var p := Vector2(x + (random.randf() - 0.5) * SPREAD, z + (random.randf() - 0.5) * SPREAD)
			var thick := smoothstep(62.0, 112.0, Vector2(p.x * 0.9, p.y + 6.0).length())
			thick = clampf(thick * 0.75 + smoothstep(0.35, 0.8, noise(p.x / 95.0 + 0.3, p.y / 95.0 + 0.7, 1)) * (thick * 0.9 + 0.03), 0.0, 1.0)
			if random.randf() > thick or shore(p) < 1.8 or _read(_paths, p) < 0.6: continue
			var kind := 0 if thick > 0.4 and random.randf() < 0.55 else 1 if random.randf() < 0.75 else 2
			stands.append(Transform3D(Basis.from_scale(Vector3.ONE * random.randf_range(0.8, 1.25)), on_ground(p, -0.15)))
			cells.append(Color((kind * 3 + random.randi() % 3) * 56, 160, 56, 80))
		z += SPREAD
	_fill(trees, stands, cells)
	for t in stands: _tree_at.append(Vector2(t.origin.x, t.origin.z))
	stands.clear()
	cells.clear()
	for n in 7000:
		var p := Vector2(random.randf() - 0.5, random.randf() - 0.5) * 230
		if shore(p) < 1.5 or _read(_paths, p) < 0.3 or noise(p.x / 50.0, p.y / 50.0, 1) < 0.25: continue
		stands.append(Transform3D(Basis(), on_ground(p)))
		cells.append(Color((6 + random.randi() % 2 if random.randf() < 0.03 else random.randi() % 6) * 16, 240, 16, 8))
	_fill(grass, stands, cells)


func _fill(into: MultiMeshInstance3D, stands: Array[Transform3D], cells: Array[Color]) -> void:
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_custom_data = true
	m.mesh = Cards.mesh()
	m.instance_count = stands.size()
	for i in stands.size():
		m.set_instance_transform(i, stands[i])
		m.set_instance_custom_data(i, cells[i])
	into.multimesh = m


## A single impact reshapes both the simulation grid and the textures already
## bound to the ground and every soldier. Keep the floor above the waterline.
func crater(at: Vector2, radius: float) -> void:
	_stamp(at, radius)
	var floor_y := maxf(WATER_LEVEL + 0.05, height(at) - 0.7)
	var drawn := _heights.duplicate()
	var map := PackedFloat32Array()
	map.resize(MAP * MAP * 2)
	for j in MAP:
		for i in MAP:
			var k := j * MAP + i
			var distance := _place(i, j).distance_to(at)
			if distance < radius:
				_heights[k] = lerpf(floor_y, _heights[k], smoothstep(radius * 0.55, radius, distance))
			drawn[k] = maxf(WATER_LEVEL, _heights[k])
			map[k * 2] = _shore[k]
			map[k * 2 + 1] = _paths[k]
	var surface := Image.create_from_data(MAP, MAP, false, Image.FORMAT_RF, drawn.to_byte_array())
	surface.convert(Image.FORMAT_RH)
	height_picture.update(surface)
	var terrain := Image.create_from_data(MAP, MAP, false, Image.FORMAT_RGF, map.to_byte_array())
	terrain.convert(Image.FORMAT_RGH)
	map_picture.update(terrain)
