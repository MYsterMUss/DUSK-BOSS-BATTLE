class_name BossAttackDef
extends Resource
## One attack. The ground shows its area for `windup` seconds before it lands.

enum Shape { CIRCLE, LANE }
enum Aim { SELF, TARGET, BEHIND }

@export var id: StringName
@export var shape := Shape.CIRCLE
@export var aim := Aim.TARGET
## The attack is lost when this part breaks. Empty: never.
@export var needs_part: StringName

## Lanes only: the boss runs down the lane itself instead of burning it with a beam.
@export var charges := false
## Lanes only: the whole lane is hit in one moment, from the boss outwards. Like a gust of wind.
@export var at_once := false
## Only at what stands in front of the boss.
@export var front_only := false
## Circles only: this many land together, each on another regiment if there are enough.
@export_range(1, 6) var copies := 1
## A flying boss comes down for it, and can be reached until it has recovered.
@export var lands := false
## The boss does not use it before this phase.
@export_range(1, 3) var from_phase := 1
## Circles only: a stone flies there and lands with the blow.
@export var thrown := false
## What the player reads when the warning starts. Empty: nothing.
@export var warning := ""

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
## Leadership a regiment loses when all of it is hit.
@export var shock := 6.0
## Soldiers that must be in the area before the boss bothers.
@export var worth := 12


func is_beam() -> bool:
	return shape == Shape.LANE and not charges and not at_once
