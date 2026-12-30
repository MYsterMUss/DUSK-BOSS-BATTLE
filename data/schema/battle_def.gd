class_name BattleDef
extends Resource
## One battle: the land, the boss and the army.

@export var title := ""
## A file art/ramps_<land>.png must exist.
@export_enum("meadow", "dunes", "snow") var land := "meadow"
@export var field_seed := 1
@export var boss: BossDef
@export var boss_at := Vector2(0, -46)
## What a marching boss is after: the camp of the army.
@export var camp := Vector2(0, 80)
## Before the battle starts, regiments may stand anywhere south of this line.
@export var deploy_from := -4.0
@export var rules: RulesDef
## Leads the army, or null: then plain standard bearers do.
@export var hero: HeroDef
@export var army: Array[RegimentPlacement]
