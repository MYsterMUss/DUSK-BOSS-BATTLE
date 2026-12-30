class_name FormationDef
extends Resource
## How the soldiers of a regiment stand, and what that is good for. A regiment has one usual formation and may know others.
## Two files may share an id: the firing line of archers and the one of machines need different distances.

enum Shape { BLOCK, SQUARE, WEDGE }

@export var id: StringName
@export var title := ""
## One line for the player.
@export var advice := ""
@export var shape := Shape.BLOCK
## Only for blocks: how far the wings stand in front of the middle, as a share of the width.
@export_range(0.0, 0.5) var bend := 0.0

@export_group("Places")
## Distance between neighbours in a rank, and between ranks.
@export var file_spacing := 1.15
@export var rank_spacing := 1.25
## Width against depth when the player does not draw a width. 4 means four times as wide as deep.
@export var default_ratio := 3.5
@export var min_files := 4
@export var min_ranks := 2

@export_group("Protection")
## Armour counts this many times against a blow from the front.
@export var front_armor := 1.0
## It has no flank and no rear.
@export var all_round := false
## Share of the harm that gets through, for blows and for beams.
@export var blow_harm := 1.0
@export var beam_harm := 1.0
## How much of the brace_multiplier of the regiment counts once it stands still. 0: it cannot brace.
@export_range(0.0, 1.0) var brace := 0.0

@export_group("Fighting")
@export var speed := 1.0
@export var attack := 1.0
## Factor for the charge_bonus of the regiment.
@export var charge := 1.0
@export var reload := 1.0
## In melee it wraps around the limb. If not, it keeps its shape and brings its front there.
@export var wraps := true
## How far from its reach it waits for a part that can only be hit while the boss is down.
@export var wait_distance := 5.0


func default_files(count: int) -> int:
	match shape:
		Shape.SQUARE: return ceili(sqrt(count))
		Shape.WEDGE: return 2 * _wedge_ranks(count) - 1
	return clamp_files(roundi(sqrt(count * default_ratio)), count)


## A square and a wedge have one width for each number of soldiers.
func clamp_files(files: int, count: int) -> int:
	if shape != Shape.BLOCK: return default_files(count)
	return clampi(files, mini(min_files, count), maxi(1, ceili(float(count) / min_ranks)))


## The number of files that fills a line of this length.
func files_for_width(width_: float, count: int) -> int:
	return clamp_files(roundi(width_ / file_spacing) + 1, count)


func width(files: int) -> float:
	return (files - 1) * file_spacing


func depth(files: int, count: int) -> float:
	return (rank_sizes(files, count).size() - 1) * rank_spacing


## How many soldiers stand in each rank, the front rank first.
func rank_sizes(files: int, count: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	var left := count
	while left > 0:
		var n := mini(2 * out.size() + 1 if shape == Shape.WEDGE else files, left)
		out.append(n)
		left -= n
	return out


## Places relative to the middle of the block. x runs to the right along the ranks, y runs forward.
## The front rank comes first, each rank from left to right, and a last rank that is not full stands in the middle.
func slots(count: int, files: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	var sizes := rank_sizes(files, count)
	var half := (sizes.size() - 1) * rank_spacing * 0.5
	for rank in sizes.size():
		for k in sizes[rank]:
			var x := (k - (sizes[rank] - 1) * 0.5) * file_spacing
			out.append(Vector2(x, half - rank * rank_spacing - _sag(x, files)))
	return out


## Where a soldier at this place looks: x to the right, y forward.
func look(at: Vector2, files: int) -> Vector2:
	if shape == Shape.SQUARE: # each side looks outwards
		if at.length() < 0.1: return Vector2(0, 1)
		return Vector2(signf(at.x), 0) if absf(at.x) > absf(at.y) else Vector2(0, signf(at.y))
	if bend <= 0.0 or files < 2: return Vector2(0, 1)
	return Vector2(-4.0 * bend * clampf(2.0 * at.x / width(files), -1.0, 1.0), 1.0).normalized()


## The ends of a bent line stand where the player drew it, its middle stands further back.
func _sag(x: float, files: int) -> float:
	if bend <= 0.0 or files < 2: return 0.0
	return bend * width(files) * (1.0 - pow(clampf(2.0 * x / width(files), -1.0, 1.0), 2.0))


func _wedge_ranks(count: int) -> int:
	return maxi(1, ceili(sqrt(count)))


func problems() -> PackedStringArray:
	var out := PackedStringArray()
	if id == &"" or title == "": out.append("no id or no title")
	if file_spacing <= 0.0 or rank_spacing <= 0.0 or speed <= 0.0 or reload <= 0.0: out.append("spacing, speed and reload must be above zero")
	if bend > 0.0 and shape != Shape.BLOCK: out.append("only a block can bend")
	return out
