class_name BattleDef
extends Resource
## One battle: the land, the army, and a boss or an enemy army.

@export var title := ""
## A file art/ramps_<land>.png must exist.
@export_enum("meadow", "dunes", "snow") var land := "meadow"
@export var field_seed := 1
@export var boss: BossDef
@export var boss_at := Vector2(0, -46)
## An enemy army instead of a boss: how many of its regiments come, and where the middle of its front stands.
@export var enemy: ArmyDef
@export_range(1, 8) var enemy_size := 3
@export var enemy_at := Vector2(0, -44)
## What a marching boss is after: the camp of the army.
@export var camp := Vector2(0, 80)
## Before the battle starts, regiments may stand anywhere south of this line.
@export var deploy_from := -4.0
@export var rules: RulesDef
## Leads the army, or null: then plain standard bearers do.
@export var hero: HeroDef
@export var army: Array[RegimentPlacement]


func problems() -> PackedStringArray:
	var out := PackedStringArray()
	if (boss == null) == (enemy == null): out.append("it needs a boss or an enemy army, and not both")
	if rules == null or army.is_empty(): out.append("no rules or no army")
	return out
