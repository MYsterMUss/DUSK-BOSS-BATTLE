class_name RunDef
extends Resource
## A run: the climb from the first level to the giant at the top. All its numbers are here.

@export_group("Climb")
## Health and damage of the foe on each level. The last level is the final boss.
@export var health := PackedFloat32Array([1.0, 1.0])
@export var damage := PackedFloat32Array([1.0, 1.0])
## The land of each level, a file art/ramps_<land>.png.
@export var lands: Array[String]
@export var names: Array[String]
@export var foes: Array[BossDef]
@export var final_boss: BossDef
@export var affixes: Array[AffixDef]
## From this level on every foe has an affix. An elite always has one more.
@export var affix_from := 3
@export var elite_health := 1.25
## Rewards to take after a normal fight and after an elite.
@export var picks := 1
@export var elite_picks := 2
## Levels, counted from 1, on which the army may rest instead of fighting.
@export var camp_levels := PackedInt32Array([4])

@export_group("Army")
## Whom the player can choose. `start` and `recruits` are for a climb without a hero.
@export var heroes: Array[HeroDef]
@export var start: Array[RegimentDef]
@export var recruits: Array[RegimentDef]
@export var most_regiments := 10
@export var rules: RulesDef
@export var boons: Array[BoonDef]
## A hero whose whole guard fell comes back after the level with this share of it.
@export_range(0.0, 1.0) var hero_returns := 0.35
## Share of the fallen that comes back after each level, and in a camp.
@export_range(0.0, 1.0) var heal := 0.35
@export_range(0.0, 1.0) var camp_heal := 0.8
## What reinforcements bring back, when they are taken as a reward.
@export_range(0.0, 1.0) var refill_heal := 0.6
## They are offered when the army is below this share of its strength.
@export_range(0.0, 1.0) var refill_below := 0.85

@export_group("Veterans")
## What each level of experience adds. A regiment gains one with each won fight.
@export var veteran_attack := 0.05
@export var veteran_defense := 3.0
@export var veteran_leadership := 1.5
@export var most_experience := 9


func levels() -> int:
	return health.size()


func relics() -> Array[BoonDef]:
	var out: Array[BoonDef] = []
	for f in foes: if f.relic: out.append(f.relic)
	return out


func hero(id: StringName) -> HeroDef:
	for h in heroes: if h.id == id: return h
	return null


## Everything that can be in a saved run.
func all_boons() -> Array[BoonDef]:
	var out := boons + relics()
	for h in heroes:
		out.append(h.gift)
		out.append_array(h.boons)
	return out


func all_regiments() -> Array[RegimentDef]:
	var out := start + recruits
	for h in heroes:
		out.append(h.guard)
		out.append_array(h.start + h.recruits)
	return out


func problems() -> PackedStringArray:
	var out := PackedStringArray()
	if damage.size() != levels() or lands.size() != levels() or names.size() != levels(): out.append("health, damage, lands and names need one entry for each level")
	if foes.filter(func(f: BossDef) -> bool: return f.first_level <= 1).size() < 2 or final_boss == null: out.append("a choice needs two foes, and the climb a final boss")
	if start.is_empty() or start.size() > most_regiments: out.append("the first army is empty or too large")
	if affixes.size() < 2 or boons.size() < 3: out.append("too few affixes or boons")
	if rules == null: out.append("no rules")
	for h in heroes: for p in h.problems(): out.append("%s: %s" % [h.id, p])
	return out
