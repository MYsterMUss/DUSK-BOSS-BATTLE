class_name RulesDef
extends Resource
## What courage, stamina, a charge and bracing do in a battle, for every regiment.
## Lists run from the best state to the worst one, in the order of Spirit.Courage and Spirit.Fatigue.

@export_group("Leadership")
## Leadership runs from 0 to 100. Lowest value for steady, shaken and wavering. Below the last one a regiment runs.
@export var courage_steps := PackedFloat32Array([70.0, 40.0, 15.0])
@export var courage_attack := PackedFloat32Array([1.0, 0.9, 0.8, 0.0])
@export var courage_reload := PackedFloat32Array([1.0, 1.1, 1.25, 1.25])
## A regiment that runs obeys again from here.
@export var rally_at := 40.0
## Points a second away from the terror of the boss, in the ranks and while running.
@export var recover := 1.5
@export var recover_running := 1.5
## Points a second near a commander, and the share of the terror that is felt there.
@export var aura_recover := 1.2
## The same for those who run: this is what brings them back.
@export var aura_rally := 4.5
@export_range(0.0, 1.0) var aura_terror := 0.5
## Points lost when the whole regiment falls at once. A tenth of it costs a tenth of this.
@export var loss_shock := 90.0
## A regiment without losses recovers to its base_leadership. Dead comrades lower that by up to this much.
@export var loss_memory := 40.0
## Losses from the side or the rear count this many times.
@export var flank_shock := 1.5
## Armour counts this many times from the side or the rear.
@export_range(0.0, 1.0) var flank_armor := 0.5
## A regiment that runs takes heart from those around it.
@export var rout_shock := 8.0
@export var rout_radius := 24.0
@export var commander_shock := 18.0
## Every part of the boss that breaks gives heart to all.
@export var cheer := 14.0
@export var run_speed := 1.25

@export_group("Fatigue")
## Stamina runs from 100 to 0. Lowest value for fresh, active, winded and tired. Below the last one: exhausted.
@export var fatigue_steps := PackedFloat32Array([80.0, 55.0, 35.0, 15.0])
@export var fatigue_speed := PackedFloat32Array([1.0, 1.0, 0.92, 0.82, 0.7])
@export var fatigue_reload := PackedFloat32Array([1.0, 1.0, 1.08, 1.2, 1.4])
@export var fatigue_defense := PackedFloat32Array([1.0, 1.0, 0.85, 0.7, 0.5])
## Stamina a second, times fatigue_drain of the regiment.
@export var march_drain := 0.8
@export var fight_drain := 1.1
## For each unit of height.
@export var climb_drain := 2.0
@export var rest := 2.2

@export_group("Charge")
## The run before it, and how long the bonus takes to fade after the first contact.
@export var charge_run := 9.0
@export var charge_seconds := 4.0

@export_group("Brace")
## Seconds of standing still before a regiment is braced.
@export var brace_seconds := 1.2
## A braced soldier who would be thrown less far than this keeps his feet.
@export var brace_holds := 2.0
## Harm that braced soldiers give back: times their number, anti_large_bonus and brace.
@export var brace_reflect := 5.0

@export_group("Men against men")
## What a blow is worth against another regiment instead of a giant.
@export var melee_on_men := 1.0
## Room between two front ranks that fight.
@export var melee_gap := 1.4
## Blows that each charging man gets back from a braced front.
@export var brace_on_men := 6.0
## What an arrow, and a bolt or stone, is worth against a man.
@export var missiles_on_men := 0.6
@export var machines_on_men := 0.3
## Share of the arrows that find a gap between shields. Each of them carries the harm of all the others, so a volley kills a
## few men instead of scratching everybody.
@export_range(0.01, 1.0) var arrows_through := 0.05

@export_group("Enemy commander")
## Seconds between two thoughts.
@export var enemy_thinks := 1.0
## How far its line goes forward at once.
@export var enemy_step := 14.0
## From this distance on each regiment attacks on its own.
@export var enemy_engage := 24.0
## So near may riders come before spears turn to them.
@export var enemy_sees_riders := 28.0
## How far its riders keep to the side on their way around.
@export var enemy_wing := 30.0
## Seconds that its last bows shoot before they close in and fight by hand. Else a battle could take ten minutes to end.
@export var enemy_patience := 45.0

@export_group("Commands")
## Resolve at the start, for each second of battle, and for each part that breaks. The commands of the standard cost it.
@export var resolve_start := 40.0
@export var resolve_grows := 1.0
@export var resolve_for_part := 25.0
@export var powers: Array[PowerDef]


func problems() -> PackedStringArray:
	var out := PackedStringArray()
	if courage_steps.size() != 3 or courage_attack.size() != 4 or courage_reload.size() != 4: out.append("courage needs 3 steps and 4 values")
	if fatigue_steps.size() != 4 or fatigue_speed.size() != 5 or fatigue_reload.size() != 5 or fatigue_defense.size() != 5: out.append("fatigue needs 4 steps and 5 values")
	if courage_steps.size() == 3 and rally_at <= courage_steps[2]: out.append("a regiment would run again at once after it rallies")
	if melee_on_men <= 0.0 or melee_gap <= 0.0 or brace_on_men <= 0.0 or missiles_on_men <= 0.0 or machines_on_men <= 0.0 or arrows_through <= 0.0: out.append("men against men: every number must be above zero")
	if enemy_thinks <= 0.0 or enemy_step <= 0.0 or enemy_engage <= 0.0: out.append("the enemy commander would never come")
	for p in powers: if p == null or not p.problems().is_empty(): out.append("a command is incomplete")
	return out
