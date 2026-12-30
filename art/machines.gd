class_name Machines
## Models of siege machines, built from planks. The colour of a corner holds the ramp row and a seed.

static var _ballista: ArrayMesh
static var _trebuchet: ArrayMesh
static var _tent: ArrayMesh
static var _chain: ArrayMesh

const CHAIN := 14.0 ## length of the chain, along +z


static func ballista() -> ArrayMesh:
	if _ballista: return _ballista
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var plank := _plank.bind(tool)
	const W := Ramp.WOOD
	const M := Ramp.METAL
	for s: float in [-1.0, 1.0]:
		plank.call(Vector3(s * 0.9, 0.45, -1.6), Vector3(s * 0.9, 0.45, 1.5), 0.32, W, 0.3 + s * 0.1)
		plank.call(Vector3(s * 0.9, 0.5, -1.0), Vector3(s * 0.35, 1.7, 0.1), 0.26, W, 0.6)
		plank.call(Vector3(s * 0.4, 1.95, 1.2), Vector3(s * 2.5, 2.05, 0.35), 0.24, W, 0.9) # the bow
		plank.call(Vector3(s * 2.5, 2.05, 0.35), Vector3(0, 1.95, -1.1), 0.07, Ramp.BONE, 0.5) # the string
		for z: float in [-1.1, 1.1]: # wheels
			for k in 4:
				var turn := k * PI / 4
				var spoke := Vector3(0, sin(turn), cos(turn)) * 0.62
				plank.call(Vector3(s * 1.25, 0.62, z) - spoke, Vector3(s * 1.25, 0.62, z) + spoke, 0.24, W, 0.15 + k * 0.05)
	plank.call(Vector3(0, 1.85, -2.0), Vector3(0, 1.85, 1.7), 0.42, W, 0.7)
	plank.call(Vector3(0, 2.15, -1.0), Vector3(0, 2.15, 2.4), 0.16, M, 0.9) # the bolt
	plank.call(Vector3(-0.6, 1.9, 1.2), Vector3(0.6, 1.9, 1.2), 0.5, M, 0.4)
	_ballista = tool.commit()
	return _ballista


## A long arm on a tall frame, thrown up by a box of stones. Its front is +z, like that of the ballista.
static func trebuchet() -> ArrayMesh:
	if _trebuchet: return _trebuchet
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var plank := _plank.bind(tool)
	const W := Ramp.WOOD
	const M := Ramp.METAL
	for s: float in [-1.0, 1.0]:
		plank.call(Vector3(s * 1.2, 0.3, -2.6), Vector3(s * 1.2, 0.3, 2.4), 0.36, W, 0.3 + s * 0.1)
		plank.call(Vector3(s * 1.2, 0.4, -1.7), Vector3(s * 0.8, 4.4, 0.2), 0.32, W, 0.6)
		plank.call(Vector3(s * 1.2, 0.4, 2.0), Vector3(s * 0.8, 4.4, 0.2), 0.32, W, 0.5)
	for z: float in [-2.4, 2.2]: plank.call(Vector3(-1.4, 0.35, z), Vector3(1.4, 0.35, z), 0.3, W, 0.2)
	plank.call(Vector3(-1.1, 4.4, 0.2), Vector3(1.1, 4.4, 0.2), 0.34, M, 0.5) # the axle
	plank.call(Vector3(0, 3.4, 2.0), Vector3(0, 7.6, -5.0), 0.34, W, 0.85) # the arm
	plank.call(Vector3(0, 1.7, 2.1), Vector3(0, 3.3, 2.1), 1.5, Ramp.ROCK, 0.6) # the box
	plank.call(Vector3(0, 7.6, -5.0), Vector3(0, 5.2, -5.4), 0.1, Ramp.BONE, 0.5) # the sling
	plank.call(Vector3(-0.35, 4.9, -5.4), Vector3(0.35, 4.9, -5.4), 0.7, Ramp.ROCK, 0.9)
	_trebuchet = tool.commit()
	return _trebuchet


## A tent of the camp: two slopes of cloth over a ridge pole.
static func tent() -> ArrayMesh:
	if _tent: return _tent
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var plank := _plank.bind(tool)
	for s: float in [-1.0, 1.0]:
		for k in 7:
			var t := k / 7.0
			plank.call(Vector3(s * lerpf(2.4, 0.15, t), lerpf(0.2, 3.1, t), -2.6), Vector3(s * lerpf(2.4, 0.15, t), lerpf(0.2, 3.1, t), 2.6), 0.62, Ramp.BONE if k % 3 else Ramp.TEAL, 0.35 + t * 0.4)
		plank.call(Vector3(s * 0.1, 0.0, s * 2.7), Vector3(s * 0.1, 3.7, s * 2.7), 0.2, Ramp.WOOD, 0.5)
	plank.call(Vector3(0, 3.45, -3.0), Vector3(0, 3.45, 3.0), 0.24, Ramp.WOOD, 0.8)
	_tent = tool.commit()
	return _tent


## Heavy links, each turned a quarter against the one before.
static func chain() -> ArrayMesh:
	if _chain: return _chain
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var plank := _plank.bind(tool)
	const LINKS := 14
	for k in LINKS:
		var z := k * CHAIN / LINKS
		var out := Vector3(0.34, 0, 0) if k % 2 else Vector3(0, 0.34, 0)
		for s: float in [-1.0, 1.0]: plank.call(out * s + Vector3(0, 0, z - 0.1), out * s + Vector3(0, 0, z + 1.1), 0.24, Ramp.METAL, 0.4 + 0.3 * s)
		for e: float in [-0.05, 1.05]: plank.call(-out + Vector3(0, 0, z + e), out + Vector3(0, 0, z + e), 0.24, Ramp.METAL, 0.5)
	_chain = tool.commit()
	return _chain


static func _plank(a: Vector3, b: Vector3, thick: float, row: int, seed_: float, tool: SurfaceTool) -> void:
	var along := b - a
	var up := Vector3.UP if absf(along.normalized().y) < 0.9 else Vector3.BACK
	var frame := Basis.looking_at(along.normalized(), up)
	var part := Cards.block(Vector3(thick, thick, along.length()), 0)
	var arrays := part.surface_get_arrays(0)
	for i in (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size():
		tool.set_color(Color(row / 32.0, seed_, 0.0))
		tool.set_normal(frame * (arrays[Mesh.ARRAY_NORMAL][i] as Vector3))
		tool.add_vertex(frame * (arrays[Mesh.ARRAY_VERTEX][i] as Vector3) + (a + b) * 0.5)
