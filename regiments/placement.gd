class_name Placement
extends RefCounted
## Where one regiment shall stand. The preview on the ground and the order use the same object,
## so soldiers always go exactly where the preview showed them.

var form: FormationDef
var middle := Vector2.ZERO
var forward := Vector2(0, -1)
var files := 1
## Above zero: the regiment wraps around `middle` at this distance instead of standing in a block.
var ring := 0.0
## How much of the circle it may use, in radians.
var sector := PI

func _init(how: FormationDef, m := Vector2.ZERO, f := Vector2(0, -1), n := 1) -> void:
	form = how
	middle = m
	forward = f
	files = n


func right() -> Vector2:
	return Vector2(-forward.y, forward.x)


func places(count: int) -> PackedVector2Array:
	if ring > 0.0: return _crescent(count)
	var out := form.slots(count, files)
	var r := right()
	for i in out.size(): out[i] = middle + r * out[i].x + forward * out[i].y
	return out


## Where a soldier on this place looks.
func facing(place: Vector2) -> Vector2:
	if ring > 0.0: return (middle - place).normalized()
	var way := form.look(Vector2(right().dot(place - middle), forward.dot(place - middle)), files)
	return right() * way.x + forward * way.y


func _crescent(count: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	var r := ring
	while out.size() < count:
		var n := mini(maxi(1, int(sector * r / form.file_spacing)), count - out.size())
		for k in n: out.append(middle - forward.rotated((k - (n - 1) * 0.5) * form.file_spacing / r) * r)
		r += form.rank_spacing
	return out


static func around(how: FormationDef, target: Vector2, look: Vector2, distance: float, part_of_circle: float, width: int) -> Placement:
	var p := Placement.new(how, target, look, width)
	p.ring = distance
	p.sector = part_of_circle
	return p


## The player drew a line from a to b: that is the front rank. Several regiments share it side by side, in the order
## they already stand in, each as wide as its numbers ask for. Drawn from left to right, they look away from the player.
static func along_line(regiments: Array[Regiment], a: Vector2, b: Vector2) -> Dictionary[Regiment, Placement]:
	var out: Dictionary[Regiment, Placement] = {}
	var along := (b - a).normalized()
	var forward := Vector2(along.y, -along.x)
	var order := regiments.duplicate()
	order.sort_custom(func(p: Regiment, q: Regiment) -> bool: return along.dot(p.middle) < along.dot(q.middle))
	const GAP := 2.5
	var need := 0.0
	for r: Regiment in order: need += r.form.width(r.form.default_files(r.count()))
	var room := maxf(0.0, a.distance_to(b) - GAP * (order.size() - 1))
	var start := 0.0
	for r: Regiment in order:
		var f := r.form
		var share := room * f.width(f.default_files(r.count())) / maxf(need, 0.01) if need > 0.0 else 0.0
		var files := f.files_for_width(share, r.count())
		var front := a + along * (start + share * 0.5)
		out[r] = Placement.new(f, front - forward * f.depth(files, r.count()) * 0.5, forward, files)
		start += maxf(share, f.width(files)) + GAP
	return out


## A click without a drag: keep width and order to each other, go there and look at `towards`.
static func around_point(regiments: Array[Regiment], point: Vector2, towards: Vector2) -> Dictionary[Regiment, Placement]:
	var out: Dictionary[Regiment, Placement] = {}
	var centre := Vector2.ZERO
	for r in regiments: centre += r.placement.middle / regiments.size()
	var forward := (towards - point).normalized() if towards.distance_to(point) > 0.1 else Vector2(0, -1)
	var old := Vector2.ZERO
	for r in regiments: old += r.placement.forward
	var turn := (old.normalized() if old.length() > 0.01 else forward).angle_to(forward)
	for r in regiments:
		out[r] = Placement.new(r.form, point + (r.placement.middle - centre).rotated(turn), forward, r.placement.files)
	return out
