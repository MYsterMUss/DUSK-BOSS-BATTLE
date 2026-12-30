class_name FormationDef
extends Resource
## How the soldiers of a regiment stand. Milestone 2 adds the five battle formations as further files of this kind.

@export var id: StringName
@export var title := ""
## Distance between neighbours in a rank, and between ranks.
@export var file_spacing := 1.15
@export var rank_spacing := 1.25
## Width against depth when the player does not draw a width. 4 means four times as wide as deep.
@export var default_ratio := 3.5
@export var min_files := 4
@export var min_ranks := 2


func default_files(count: int) -> int:
	return clamp_files(roundi(sqrt(count * default_ratio)), count)


func clamp_files(files: int, count: int) -> int:
	return clampi(files, mini(min_files, count), maxi(1, ceili(float(count) / min_ranks)))


## The number of files that fills a line of this length.
func files_for_width(width: float, count: int) -> int:
	return clamp_files(roundi(width / file_spacing) + 1, count)


func width(files: int) -> float:
	return (files - 1) * file_spacing


func depth(files: int, count: int) -> float:
	return (ceili(float(count) / files) - 1) * rank_spacing


## Places relative to the middle of the block. x runs to the right along the ranks, y runs forward.
## The front rank comes first, each rank from left to right, and a last rank that is not full stands in the middle.
func slots(count: int, files: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(count)
	var half := depth(files, count) * 0.5
	for i in count:
		var rank := i / files
		var in_rank := mini(files, count - rank * files)
		out[i] = Vector2((i % files - (in_rank - 1) * 0.5) * file_spacing, half - rank * rank_spacing)
	return out
