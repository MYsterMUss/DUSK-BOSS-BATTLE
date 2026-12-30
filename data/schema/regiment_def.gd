class_name RegimentDef
extends Resource
## One kind of regiment. Every number of a regiment lives here, none in code.
## Fields marked M2 and M5 are part of the schema now, so files do not change later, but nothing reads them before that milestone.

enum Role { INFANTRY, SPEAR, SKIRMISHER, CAVALRY, DIRECT_ARTILLERY, ARC_ARTILLERY, COMMANDER }
enum Arc { NONE, FLAT_LOS, HIGH_ARC }

@export var id: StringName
@export var title := ""
@export var role := Role.INFANTRY
@export var formation: FormationDef

@export_group("Body")
@export var unit_count := 120
@export var hp_per_soldier := 100.0
@export var armor := 20.0
## Heavy soldiers are thrown less far.
@export var mass := 1.0
## Units of ground a second. A soldier is 1.75 units tall.
@export var move_speed := 4.5

@export_group("Melee")
@export var melee_attack := 10.0
## Added against anything as large as a boss.
@export var anti_large_bonus := 0.0
@export var melee_reach := 2.2
@export var melee_defense := 10.0 ## M2
@export var charge_bonus := 0.0 ## M2
@export var brace_multiplier := 1.0 ## M2

@export_group("Shooting")
@export var arc_type := Arc.NONE
@export var missile_damage := 0.0
@export var attack_range := 0.0
@export var reload_seconds := 3.0
## 0 is stopped by armour, 1 ignores it. Used in melee and for missiles.
@export_range(0.0, 1.0) var armor_piercing := 0.1
@export var friendly_fire_radius := 0.0 ## M2

@export_group("Spirit")
@export var base_leadership := 60.0 ## M2
@export var fatigue_drain := 1.0 ## M2
@export_range(0, 9) var xp_veterancy_level := 0 ## M5

@export_group("Look")
## Row on art/sheet.png: 0 spear, 1 sword, 2 archer, 3 crew
@export var sprite_row := 0
## Row on the ramps (see Ramp). Never pick a colour of the land the regiment fights on.
@export var cloth := Ramp.AMBER
## People for each machine. 0: the regiment is made of people.
@export var crew := 0


func is_ranged() -> bool:
	return arc_type != Arc.NONE


func problems() -> PackedStringArray:
	var out := PackedStringArray()
	if id == &"": out.append("no id")
	if formation == null: out.append("no formation")
	if unit_count < 1 or hp_per_soldier <= 0.0 or move_speed <= 0.0 or mass <= 0.0: out.append("body numbers must be above zero")
	if is_ranged() and (missile_damage <= 0.0 or attack_range <= 0.0 or reload_seconds <= 0.0): out.append("shoots, but has no damage, range or reload time")
	return out
