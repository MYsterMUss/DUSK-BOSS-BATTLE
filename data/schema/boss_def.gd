class_name BossDef
extends Resource
## A boss: its scene, its parts, its attacks and how it moves.

@export var id: StringName
@export var title := ""
@export var epithet := ""
## What the player should bring, for the choice of the way up.
@export var hint := ""
## It does not stand on the way before this level.
@export var first_level := 1
## Offered as a reward to whoever beats it.
@export var relic: BoonDef
## Difficulty shown as diamonds, 1 to 3.
@export_range(1, 3) var pips := 1
## A scene with a Boss at its root and one BossPart node for each entry of `parts`.
@export var scene: PackedScene
@export var parts: Array[BossPartDef]
@export var attacks: Array[BossAttackDef]

@export_group("Movement")
@export var walk_speed := 3.2
## Share of the walking speed that is left when the part that carries it is broken.
@export_range(0.0, 1.0) var lame_speed := 0.35
@export var turn_speed := 0.6
## It stops walking this close to its target.
@export var keep_distance := 9.0
@export var footfall_radius := 3.0
@export var footfall_damage := 90.0

@export_group("Phases")
## A new phase begins each time the health of all parts together falls below one of these shares.
@export var phase_at: PackedFloat32Array = []
## Cooldowns are multiplied with this in each new phase.
@export var phase_haste := 0.85

@export_group("Flight")
## Melee reaches it only while it is low: when it is down, when it lands for an attack, or when the part that carries it is broken.
@export var flies := false
@export var altitude := 16.0
## When it is brought down it falls for this long, and lands on whoever stands below.
@export var fall_seconds := 1.1
@export var crash_radius := 10.0
@export var crash_damage := 120.0
## Added to the scatter of everything that flies in a high arc, while the boss is in the air.
@export_range(0.0, 1.0) var wind := 0.0

@export_group("March")
## It does not look for regiments. It walks to the camp behind the army, and the battle is lost when it arrives.
@export var marches := false
## Where it comes from. Far away gives the army time.
@export var starts_at := Vector2(0, -34)
## Share of its speed that is left while braced regiments stand in its way.
@export_range(0.0, 1.0) var pinned_speed := 0.4

@export_group("Terror")
## Leadership a second that regiments lose right beside it. Falls to nothing at the radius. None while it is down.
@export var terror := 1.2
@export var terror_radius := 40.0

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
	for p in parts:
		if p.hp <= 0.0: out.append("%s has no health" % p.id)
		if p.front_guard != &"" and part(p.front_guard) == null: out.append("the front of %s is guarded by %s, which does not exist" % [p.id, p.front_guard])
		if p.guarded_by != &"" and part(p.guarded_by) == null: out.append("%s is guarded by %s, which does not exist" % [p.id, p.guarded_by])
	for a in attacks:
		if a.needs_part != &"" and part(a.needs_part) == null: out.append("%s needs %s, which does not exist" % [a.id, a.needs_part])
		if a.from_phase > phase_at.size() + 1: out.append("%s waits for a phase that never comes" % a.id)
		if a.windup < 0.5: out.append("%s gives the player less than half a second" % a.id)
	return out
