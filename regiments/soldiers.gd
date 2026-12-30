class_name Soldiers
extends RefCounted
## The soldiers of one regiment as plain numbers. The same numbers go to the graphics card, which works out where
## everybody is between two events. So a marching regiment costs nothing here until its orders change.

## Twelve numbers for each soldier, three pixels of the data picture (see shaders/regiment.gdshaderinc):
## start x, start z, goal x, goal z | start time, end time, mode, seed | facing x, facing z, turn, free
const STRIDE := 12
enum Mode { MARCH, THROWN, FALLEN, GONE }

var count := 0
var data := PackedFloat32Array()
var hp := PackedFloat32Array()
## Living soldiers in the order of their places: the front rank first.
var ranks := PackedInt32Array()
## Set when the graphics card has to be told.
var changed := true

## Soldiers in the air who will stand up again: number and landing time.
var _landing: Array[Vector2] = []


func _init(n: int, health: float, seeds: RandomNumberGenerator) -> void:
	count = n
	data.resize(n * STRIDE)
	hp.resize(n)
	hp.fill(health)
	for i in n:
		data[i * STRIDE + 7] = seeds.randf()
		ranks.append(i)


func alive() -> int:
	return ranks.size()


func mode(i: int) -> Mode:
	return int(data[i * STRIDE + 6]) as Mode


## Where a soldier is now. The shader does the same sum.
func at(i: int, now: float) -> Vector2:
	var o := i * STRIDE
	var long := data[o + 5] - data[o + 4]
	var t := 1.0 if long <= 0.0 else clampf((now - data[o + 4]) / long, 0.0, 1.0)
	return Vector2(lerpf(data[o], data[o + 2], t), lerpf(data[o + 1], data[o + 3], t))


## On his feet and at his place.
func is_standing(i: int, now: float) -> bool:
	return mode(i) == Mode.MARCH and data[i * STRIDE + 5] <= now


func is_up(i: int) -> bool:
	return hp[i] > 0.0 and mode(i) == Mode.MARCH


func seed_of(i: int) -> float:
	return data[i * STRIDE + 7]


func goal(i: int) -> Vector2:
	return Vector2(data[i * STRIDE + 2], data[i * STRIDE + 3])


func stand(i: int, place: Vector2, facing: Vector2) -> void:
	_write(i, place, place, 0.0, 0.0, Mode.MARCH, facing, 0.0)


## Walk from here to a place. Returns the time of arrival.
func march(i: int, place: Vector2, now: float, speed: float, facing: Vector2) -> float:
	if mode(i) != Mode.MARCH: return now # still in the air: the regiment sends him on when he lands
	var here := at(i, now)
	var end := now + here.distance_to(place) / speed
	_write(i, here, place, now, end, Mode.MARCH, facing, 0.0)
	return end


## He has left the field alive. Nobody draws him any more.
func vanish(i: int) -> void:
	var here := goal(i)
	_write(i, here, here, 0.0, 0.0, Mode.GONE, Vector2(0, 1), 0.0)


func throw(i: int, place: Vector2, now: float, seconds: float, turn: float) -> void:
	var dies := hp[i] <= 0.0
	_write(i, at(i, now), place, now, now + seconds, Mode.FALLEN if dies else Mode.THROWN, Vector2(data[i * STRIDE + 8], data[i * STRIDE + 9]), turn)
	if not dies: _landing.append(Vector2(i, now + seconds + 0.7)) # and a moment to get up


func is_anybody_in_the_air() -> bool:
	return not _landing.is_empty()


## Some of those who fell get up where they lie. The first man is skipped when he is a hero. Returns how many.
func raise(most: int, health: float, now: float, from := 0) -> int:
	var here := {}
	for i in ranks: here[i] = true
	var n := 0
	for i in range(from, count):
		if n >= most: break
		if hp[i] > 0.0 or here.has(i) or mode(i) != Mode.FALLEN or data[i * STRIDE + 5] > now: continue
		hp[i] = health
		stand(i, goal(i), Vector2(data[i * STRIDE + 8], data[i * STRIDE + 9]))
		ranks.append(i)
		n += 1
	return n


## For each point the nearest soldier on his feet within reach, or -1. Two plain loops over 120 men each cost too much,
## so the soldiers are sorted into square cells as wide as the reach, and only nine cells are looked at.
func nearest_to(points: PackedVector2Array, reach: float, now: float) -> PackedInt32Array:
	var cells: Dictionary[Vector2i, Array] = {}
	var spots := PackedVector2Array()
	spots.resize(count)
	for i in ranks:
		if not is_up(i): continue
		spots[i] = at(i, now)
		var cell := Vector2i((spots[i] / reach).floor())
		if not cells.has(cell): cells[cell] = []
		cells[cell].append(i)
	var out := PackedInt32Array()
	for p in points:
		var home := Vector2i((p / reach).floor())
		var best := -1
		var near := reach * reach
		for x in range(home.x - 1, home.x + 2):
			for y in range(home.y - 1, home.y + 2):
				for i: int in cells.get(Vector2i(x, y), []):
					var far := p.distance_squared_to(spots[i])
					if far <= near:
						near = far
						best = i
		out.append(best)
	return out


## Everybody on his feet this close to one point, the nearest first.
func around(point: Vector2, reach: float, now: float) -> Array[int]:
	var far: Dictionary[int, float] = {}
	for i in ranks:
		if not is_up(i): continue
		var d := point.distance_to(at(i, now))
		if d <= reach: far[i] = d
	var out: Array[int] = far.keys()
	out.sort_custom(func(a: int, b: int) -> bool: return far[a] < far[b])
	return out


## Numbers of the soldiers who are back on their feet.
func landed(now: float) -> PackedInt32Array:
	var out := PackedInt32Array()
	for k in range(_landing.size() - 1, -1, -1):
		if _landing[k].y > now: continue
		var i := int(_landing[k].x)
		_landing.remove_at(k)
		if hp[i] <= 0.0: continue
		stand(i, goal(i), Vector2(data[i * STRIDE + 8], data[i * STRIDE + 9]))
		out.append(i)
	return out


## Take the dead out of the ranks. Whoever stands at the back steps forward, everybody else keeps his place.
## Returns the places that have a new man.
func close_ranks() -> PackedInt32Array:
	var moved := PackedInt32Array()
	var k := 0
	while k < ranks.size():
		if hp[ranks[k]] > 0.0:
			k += 1
			continue
		var last := ranks[ranks.size() - 1]
		ranks.resize(ranks.size() - 1)
		if k < ranks.size():
			ranks[k] = last
			moved.append(k)
	return moved


## Give the places out again so that paths cross as little as possible: the foremost take the front rank,
## and in each rank the leftmost take the left end. sizes: how many stand in each rank.
func sort_ranks(now: float, forward: Vector2, sizes: PackedInt32Array) -> void:
	var right := Vector2(-forward.y, forward.x)
	var keys := {}
	for i in ranks: keys[i] = at(i, now)
	var order := Array(ranks)
	order.sort_custom(func(a: int, b: int) -> bool: return forward.dot(keys[a]) > forward.dot(keys[b]))
	ranks.clear()
	var start := 0
	for n in sizes:
		var rank := order.slice(start, start + n)
		start += n
		rank.sort_custom(func(a: int, b: int) -> bool: return right.dot(keys[a]) < right.dot(keys[b]))
		ranks.append_array(PackedInt32Array(rank))


func middle(now: float) -> Vector2:
	var sum := Vector2.ZERO
	for i in ranks: sum += at(i, now)
	return sum / maxi(1, ranks.size())


func _write(i: int, from: Vector2, to: Vector2, start: float, end: float, how: Mode, facing: Vector2, turn: float) -> void:
	var o := i * STRIDE
	data[o] = from.x; data[o + 1] = from.y; data[o + 2] = to.x; data[o + 3] = to.y
	data[o + 4] = start; data[o + 5] = end; data[o + 6] = how
	data[o + 8] = facing.x; data[o + 9] = facing.y; data[o + 10] = turn
	changed = true
