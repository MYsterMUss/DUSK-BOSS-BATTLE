class_name BossDef
extends Resource
## A boss: its scene, its parts, its attacks and how it moves.

@export var id: StringName
@export var title := ""
@export var epithet := ""
## Difficulty shown as diamonds, 1 to 3.
@export_range(1, 3) var pips := 1
## A scene with a Boss at its root and one BossPart node for each entry of `parts`.
@export var scene: PackedScene
@export var parts: Array[BossPartDef]
@export var attacks: Array[BossAttackDef]
@export var phase_names: PackedStringArray
@export var tactics := ""

@export_group("Movement")
@export var walk_speed := 3.2
## Share of the walking speed that is left when the part that carries it is broken.
@export_range(0.0, 1.0) var lame_speed := 0.35
@export var turn_speed := 0.6
## It stops walking this close to its target.
@export var keep_distance := 9.0
@export var footfall_radius := 3.0
@export var footfall_damage := 90.0

@export_group("Stagger")
@export var stagger_seconds := 4.5
@export var stagger_damage := 2.0


func part(name: StringName) -> BossPartDef:
	for p in parts:
		if p.id == name: return p
	return null


func problems() -> PackedStringArray:
	var out := PackedStringArray()
	if scene == null: out.append("no scene")
	if not parts.any(func(p: BossPartDef) -> bool: return p.vital): out.append("no vital part: it could never die")
	var seen := {}
	for p in parts:
		if seen.has(p.id): out.append("duplicate part %s" % p.id)
		seen[p.id] = true
		if p.hp <= 0.0: out.append("%s has no health" % p.id)
		if p.guarded_by != &"" and part(p.guarded_by) == null: out.append("%s is guarded by %s, which does not exist" % [p.id, p.guarded_by])
	for a in attacks:
		if a.first_phase > maxi(1, phase_names.size()): out.append("unreachable attack %s" % a.id)
		if a.needs_part != &"" and part(a.needs_part) == null: out.append("%s needs %s, which does not exist" % [a.id, a.needs_part])
		if a.windup < 0.5: out.append("%s gives the player less than half a second" % a.id)
	return out
