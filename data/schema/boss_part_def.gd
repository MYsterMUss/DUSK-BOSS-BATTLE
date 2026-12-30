class_name BossPartDef
extends Resource
## One part of a boss that can be aimed at and broken.

enum Kind { ARMOR_SHELL, SHIELD_EMITTER, WEAK_CORE, MOBILITY_LIMB }
enum Melee { ALWAYS, WHILE_STAGGERED, NEVER }

## The same name as the BossPart node in the scene of the boss.
@export var id: StringName
@export var title := ""
@export var kind := Kind.ARMOR_SHELL
@export var hp := 1000.0
## Percent of a blow that this part swallows, before armour piercing.
@export_range(0.0, 95.0) var armor := 50.0
## Cannot be hurt while this part still stands. Empty: always open.
@export var guarded_by: StringName
@export var melee := Melee.ALWAYS
## Harm counts this many times when it comes from the front or from the rear of the boss.
@export var front_harm := 1.0
@export var rear_harm := 1.0
## When this part is broken, a blow from the front counts fully. Empty: it never does.
@export var front_guard: StringName
## Distance from the middle of the part at which soldiers stand to hit it.
@export var foot_radius := 2.6
## Below this share of its health the part shows cracks and loses part of its armour.
@export_range(0.0, 1.0) var cracked_at := 0.5
@export_range(0.0, 1.0) var cracked_armor := 0.6
## The boss staggers each time health falls below one of these shares. 0 is the moment it breaks.
@export var stagger_at: PackedFloat32Array = [0.0]
## Blows against a braced regiment wear this down. At zero the boss staggers and it is full again. 0: cannot be worn down.
@export var posture := 0.0
@export var posture_recover := 60.0
## The boss walks on it, and limps when it breaks.
@export var carries := false
## The boss dies when every vital part is broken.
@export var vital := false
## One line for the player.
@export var advice := ""
