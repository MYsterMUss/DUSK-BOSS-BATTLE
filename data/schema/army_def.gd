class_name ArmyDef
extends Resource
## An enemy army: which regiments come, in which order they join as it grows, and where they stand at the start.

const MOST := 8 ## regiments
const ROW := 4 ## regiments side by side on foot
const GAP := 2.5
const BEHIND := 12.0

@export var id: StringName
@export var title := ""
## One line for the player.
@export var hint := ""
## The first level of a climb it can appear on.
@export var first_level := 1
## The first three always come, the others join from left to right.
@export var regiments: Array[RegimentDef]


## Places for the first regiments, facing south. at: the middle of the front.
## Men on foot in front, bows behind them, riders at the sides.
func line_up(size: int, at: Vector2) -> Array[RegimentPlacement]:
	var out: Array[RegimentPlacement] = []
	var come := regiments.slice(0, size)
	var foot := come.filter(func(d: RegimentDef) -> bool: return not d.is_ranged() and not d.mounted)
	var bows := come.filter(func(d: RegimentDef) -> bool: return d.is_ranged())
	var riders := come.filter(func(d: RegimentDef) -> bool: return d.mounted and not d.is_ranged())
	var deep := 0.0
	var half := 0.0 # of the front row
	for row: Array in [foot.slice(0, ROW), foot.slice(ROW), bows]:
		if row.is_empty(): continue
		var wide := _stand(row, at - Vector2(0, deep), out)
		if deep == 0.0: half = wide * 0.5
		deep += BEHIND
	var sides: Array[float] = [half, half]
	for k in riders.size():
		var wide := _width(riders[k])
		var way := -1.0 if k % 2 else 1.0
		var x := sides[k % 2] + (GAP if sides[k % 2] > 0.0 else 0.0) + wide * 0.5
		sides[k % 2] = x + wide * 0.5
		out.append(_place(riders[k], at + Vector2(x * way, 0)))
	return out


## One row side by side. Returns how wide it is.
func _stand(row: Array, middle: Vector2, out: Array[RegimentPlacement]) -> float:
	var wide := GAP * (row.size() - 1)
	for d: RegimentDef in row: wide += _width(d)
	var x := -wide * 0.5
	for d: RegimentDef in row:
		out.append(_place(d, middle + Vector2(x + _width(d) * 0.5, 0)))
		x += _width(d) + GAP
	return wide


func _width(d: RegimentDef) -> float:
	return d.formation.width(d.formation.default_files(d.unit_count))


func _place(d: RegimentDef, at: Vector2) -> RegimentPlacement:
	var p := RegimentPlacement.new()
	p.def = d
	p.at = at
	return p


func problems() -> PackedStringArray:
	var out := PackedStringArray()
	if id == &"" or title == "" or hint == "": out.append("no id, title or hint")
	if regiments.size() != MOST: out.append("%d regiments instead of %d" % [regiments.size(), MOST])
	for d in regiments: if d == null or d.crew > 0 or d.aura_radius > 0.0: out.append("a regiment is missing, or is a machine or a hero")
	return out
