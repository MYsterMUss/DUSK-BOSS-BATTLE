class_name Cards
## Meshes shared by everything that is drawn as a flat card or a rough block.

static var _card: ArrayMesh


## A card one wide and one high that stands on its lower edge. The shaders give it its size.
static func mesh() -> ArrayMesh:
	if _card: return _card
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-0.5, 0, 0), Vector3(0.5, 0, 0), Vector3(-0.5, 1, 0), Vector3(0.5, 1, 0)])
	arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, 1), Vector2(1, 1), Vector2(0, 0), Vector2(1, 0)])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 2, 1, 1, 2, 3])
	_card = ArrayMesh.new()
	_card.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return _card


## A block with cut edges whose corners were knocked about. The seed decides how; 0 is a clean plank.
static func block(size: Vector3, look: int) -> ArrayMesh:
	var random := RandomNumberGenerator.new()
	random.seed = 900 + look * 17
	var least := minf(size.x, minf(size.y, size.z))
	var cut := least * (random.randf_range(0.10, 0.18) if look else 0.05)
	var knock := least * 0.12 if look else 0.0
	var corner := {}
	for sx: int in [-1, 1]:
		for sy: int in [-1, 1]:
			for sz: int in [-1, 1]:
				var side := Vector3(sx, sy, sz)
				var at := side * (size * 0.5) - side * Vector3(random.randf(), random.randf(), random.randf()) * knock
				for axis in 3: # three points around each corner, each pulled in along two axes
					var p := at
					for other in 3: if other != axis: p[other] -= side[other] * cut
					corner[[sx, sy, sz, axis]] = p
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var face := func(ring: Array) -> void:
		var middle := Vector3.ZERO
		for p: Vector3 in ring: middle += p / ring.size()
		var n := (ring[1] - ring[0] as Vector3).cross(ring[2] - ring[0]).normalized()
		if n.dot(middle) < 0.0:
			ring.reverse()
			n = -n
		for i in range(2, ring.size()): # Godot wants the front side clockwise
			points.append_array([ring[0], ring[i], ring[i - 1]])
			normals.append_array([n, n, n])
	var at := func(axis: int, s0: int, s1: int, s2: int, which: int) -> Vector3:
		var key := [0, 0, 0, which]
		key[axis] = s0
		key[(axis + 1) % 3] = s1
		key[(axis + 2) % 3] = s2
		return corner[key]
	for axis in 3:
		for s: int in [-1, 1]:
			face.call([at.call(axis, s, -1, -1, axis), at.call(axis, s, 1, -1, axis), at.call(axis, s, 1, 1, axis), at.call(axis, s, -1, 1, axis)])
			for r: int in [-1, 1]:
				var j := (axis + 1) % 3
				var k := (axis + 2) % 3
				face.call([at.call(axis, -1, s, r, j), at.call(axis, 1, s, r, j), at.call(axis, 1, s, r, k), at.call(axis, -1, s, r, k)])
	for sx: int in [-1, 1]:
		for sy: int in [-1, 1]:
			for sz: int in [-1, 1]: face.call([corner[[sx, sy, sz, 0]], corner[[sx, sy, sz, 1]], corner[[sx, sy, sz, 2]]])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh_ := ArrayMesh.new()
	mesh_.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh_
