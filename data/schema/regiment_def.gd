class_name RegimentDef
extends Resource
## One kind of regiment. Every number of a regiment lives here, none in code.
## The field marked M5 is part of the schema now, so files do not change later, but nothing reads it before that milestone.

enum Role { INFANTRY, SPEAR, SKIRMISHER, CAVALRY, DIRECT_ARTILLERY, ARC_ARTILLERY, COMMANDER }
enum Arc { NONE, FLAT_LOS, HIGH_ARC }

@export var id: StringName
@export var title := ""
@export var role := Role.INFANTRY
## How it usually stands, and what else it has learned.
@export var formation: FormationDef
@export var formations: Array[FormationDef]

## What helps against it. Only for regiments of an enemy army.
@export var advice := ""

@export_group("Body")
@export var unit_count := 120
@export var hp_per_soldier := 100.0
@export var armor := 20.0
## Heavy soldiers are thrown less far.
@export var mass := 1.0
## Units of ground a second. A soldier is 1.75 units tall.
@export var move_speed := 4.5
## On horseback: spears do more harm to it.
@export var mounted := false

@export_group("Melee")
@export var melee_attack := 10.0
## Added against anything as large as a boss.
@export var anti_large_bonus := 0.0
@export var melee_reach := 2.2
## Works like armour against blows, not against beams. Tired soldiers have less of it.
@export var melee_defense := 10.0
## Added to each blow right after a run, fading.
@export var charge_bonus := 0.0
## A braced regiment is this many times as heavy, if its formation braces fully.
@export var brace_multiplier := 1.0

@export_group("Shooting")
## FLAT_LOS needs a free line and hits friends who step into it. HIGH_ARC flies over friends, but some missiles fall short.
@export var arc_type := Arc.NONE
@export var missile_damage := 0.0
@export var min_range := 0.0
@export var attack_range := 0.0
@export var reload_seconds := 3.0
## 0 is stopped by armour, 1 ignores it. Used in melee and for missiles.
@export_range(0.0, 1.0) var armor_piercing := 0.1
## FLAT_LOS: half the width of the line of fire. HIGH_ARC: how far around the spot a stray missile hurts.
@export var friendly_fire_radius := 0.0
## HIGH_ARC: share of the missiles that come down around the target instead of on it.
@export_range(0.0, 1.0) var scatter := 0.0
## Shoots on the march, too.
@export var shoots_moving := false
## How much the wind of a flying boss adds to that.
@export var wind_share := 1.0

@export_group("Spirit")
@export_range(0.0, 100.0) var base_leadership := 75.0
@export var fatigue_drain := 1.0
## A commander steadies and rallies everybody within this distance. 0: not a commander.
@export var aura_radius := 0.0
@export_range(0, 9) var xp_veterancy_level := 0 ## M5

@export_group("Leader")
## The first man is a hero with this much health. 0: nobody special.
@export var leader_health := 0.0
## The hero fights like this many men.
@export var leader_might := 0.0
## Row on art/hero_sprites.png.
@export var leader_picture := 0

@export_group("Look")
## Row on art/sheet.png: 0 spear, 1 sword, 2 archer, 3 crew, 4 standard bearer, 5 rider, 6 hammer, 7 warden,
## 13 rider with a bow, 14 star caller
@export var sprite_row := 0
## Row on the ramps (see Ramp). Never pick a colour of the land the regiment fights on.
@export var cloth := Ramp.AMBER
## People for each machine. 0: the regiment is made of people.
@export var crew := 0


func knows(form: StringName) -> FormationDef:
	if formation.id == form: return formation
	for f in formations: if f.id == form: return f
	return null


func is_ranged() -> bool:
	return arc_type != Arc.NONE


func problems() -> PackedStringArray:
	var out := PackedStringArray()
	if id == &"": out.append("no id")
	if formation == null: out.append("no formation")
	if unit_count < 1 or hp_per_soldier <= 0.0 or move_speed <= 0.0 or mass <= 0.0: out.append("body numbers must be above zero")
	if is_ranged() and (missile_damage <= 0.0 or attack_range <= 0.0 or reload_seconds <= 0.0): out.append("shoots, but has no damage, range or reload time")
	if is_ranged() and min_range >= attack_range: out.append("its shortest range is not below its longest")
	if base_leadership <= 15.0: out.append("it would run at once")
	if role == Role.COMMANDER and aura_radius <= 0.0: out.append("a commander without an aura")
	for f in formations: if f == null or formation and f.id == formation.id: out.append("a formation is missing or listed twice")
	return out
