class_name BossAttackDef
extends Resource
## One attack. The ground shows its area for `windup` seconds before it lands.

enum Shape { CIRCLE, LANE }
enum Aim { SELF, TARGET }

@export var id: StringName
@export var shape := Shape.CIRCLE
@export var aim := Aim.TARGET
## The attack is lost when this part breaks. Empty: never.
@export var needs_part: StringName

@export_group("Area")
@export var radius := 8.0
## Only for lanes: how far the beam runs along the ground, and how wide it burns.
@export var length := 30.0
@export var width := 5.0
## How far from the boss the middle of the area may be.
@export var min_range := 0.0
@export var max_range := 12.0

@export_group("Time")
@export var windup := 1.4
## A circle lands at once. A lane burns from one end to the other in this time.
@export var active := 0.2
@export var recover := 0.8
@export var cooldown := 7.0

@export_group("Harm")
## In the middle of the area. At its edge a third of it.
@export var damage := 150.0
@export var knockback := 7.0
## Soldiers that must be in the area before the boss bothers.
@export var worth := 12

@export_group("Tactics")
@export_range(1, 3) var first_phase := 1
@export var warning := ""
## A ram hits the entire lane at once. A beam travels along it.
@export var sweep := true
@export var projectile := false
