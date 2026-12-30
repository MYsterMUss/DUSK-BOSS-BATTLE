# Army Battles Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** One battle against an enemy army of 3 to 8 regiments that can be started alone, played with the mouse, and won or lost by formations, flanks, charges and courage.

**Architecture:** The enemy uses the same `Regiment` as the player, in a list of its own (`Battle.enemies`). A part of a giant and a regiment both extend a new class `Target`, so orders, missiles and rings have one path. `EnemyCommander` gives the enemy's orders through `Commander.order_*`, and only `Battle.tick()` moves it.

**Tech Stack:** Godot 4.7.2, GDScript, `.tres` data files, the test runner in `tests/run.gd`.

**Spec:** `docs/superpowers/specs/2026-12-30-map-and-armies-design.md`, section "Battles between two armies"

**This is plan 1 of 3.** Plan 2 is the map with four levels, plan 3 the balance of whole climbs. `run/` does not change here, and the climb still plays as today after this plan.

## Global Constraints

- Work on branch `claude/army-battles`, started from `claude/umberdial`. Open a pull request against `claude/umberdial`. Never push to `main`
- Numbers belong in `data/*.tres`, never in code
- Only `Battle.tick()` moves the battle: no timers, tweens or `_process` in rules
- Orders go through `Commander.order_*`. Ask `Regiment.obeys()`, not `is_alive()`, before giving one
- `Battle.regiments` keeps meaning the army of the player
- `regiments/soldiers.gd` `at()` and `shaders/regiment.gdshaderinc` do not change
- Battles against giants must play exactly as before. All 110 tests that exist now keep passing
- Text that people read is plain English without idioms
- Commit the `.uid` files that Godot writes. Do not add the untracked folders `GOLEM/ HERO/ HOLY/ MONSTER/ nature/`
- Enemy armies have no machines and no hero

**Commands.** Set `GODOT` to the console program of Godot 4.7.2. After adding a file with a `class_name`, import once and look for `SCRIPT ERROR`:

```sh
"$GODOT" --headless --path . --import
"$GODOT" --headless --path . -s tests/run.gd -- melee      # one file
# all files, four at a time (about 45 seconds). No line may say FAILED
ls tests/test_*.gd | sed 's/.*test_//;s/\.gd//' | xargs -P 4 -I{} sh -c '"$GODOT" --headless --path . -s tests/run.gd -- {} || echo "FAILED {}"'
```

`GODOT` must be exported for the last one. "Run all" below means that command.

## Decisions made here

The spec leaves these open. The owner can change each of them.

- A star or a lance hurts **both sides** in its circle. The spec says "everybody"
- An enemy regiment gives resolve and heart only the **first** time it breaks, or a player could farm one that comes back
- A regiment does not regain courage while it is in melee. Without a giant there is no terror, and it would otherwise recover all the time. This holds only in army battles
- The red flags of the enemy are also the flag colour of Brannoc's hammerers and guard. The dark clothes and the red rings tell them apart. Look at this in Task 9
- `anti_large_bonus` needs to know who rides, so `RegimentDef` gets `mounted`

## Review Focus

1. An enemy that is held by chains and then loses courage: it must stay until the chains end and then run. Today's rout code would let it vanish on the spot (Task 6)
2. Two regiments sent at the same enemy from the same side: they stand beside each other, not inside each other (Task 3)
3. A star, or arrows, that land after their target has run or died: no error, and no harm to somebody far away (Tasks 4 and 6)
4. An order to attack given before the battle starts: nobody moves until it starts (Task 3)
5. The player only waits, or only bows are left: the battle still ends (Tasks 7 and 8)

## Files

| File | Job |
|---|---|
| `battle/target.gd` (new) | What can be attacked: a part of a giant or a regiment |
| `data/schema/army_def.gd` (new) | One enemy army, and where its regiments stand |
| `data/armies/*.tres` (new) | Six armies |
| `data/regiments/foe_{spears,swords,bows,riders,hammers}.tres` (new) | Enemy regiments |
| `data/battles/meadow_army.tres` (new) | The battle alone |
| `command/enemy_commander.gd` (new) | Decides for the enemy |
| `battle/battle.gd` | Two armies, no giant needed, how it ends |
| `regiments/regiment.gd`, `regiments/soldiers.gd` | Melee, harm and being a target |
| `effects/shots.gd`, `command/powers.gd`, `effects/effects.gd` | Missiles and commands on a regiment |
| `command/commander.gd`, `ui/` | Pointing at an enemy, and showing it |
| `tests/captain.gd`, `tests/skirmish.gd` (new) | Playing and tuning without a screen |

---

### Task 1: One kind of target

No behaviour changes. This makes room for regiments as targets.

**Files:** Create `battle/target.gd`. Modify `bosses/boss_part.gd`, `bosses/boss.gd:231`, `regiments/regiment.gd`, `effects/shots.gd`, `command/commander.gd`, `command/powers.gd`, `battle/battle.gd`, `ui/hud.gd`, `ui/signs.gd`, `tests/test_input.gd`, `tests/test_formations.gd:177`. Test: `tests/test_target.gd`

**Interfaces — produces:**

```gdscript
class_name Target extends Node3D          # every function has a harmless default
func title() -> String
func advice() -> String
func share() -> float                      # 1 whole, 0 gone
func is_broken() -> bool
func is_open() -> bool
func is_reachable() -> bool
func limb_count() -> int                   # 1
func nearest_limb(from: Vector2) -> int    # 0
func foot(limb: int) -> Vector2
func foot_radius() -> float
func heart(limb: int) -> Vector3
func aim(random: RandomNumberGenerator) -> Vector3
func side(from: Vector2, high := false) -> float   # 1.0
func land(volley: Shots.Volley) -> void    # its missiles arrive
```

- `BossPart extends Target`. `land()` is the last line of today's `Shots.tick()`: nothing when broken, otherwise `hurt(power, piercing, side)`
- `Regiment extends Target`: `title()` is `def.title`, `share()` is `count() / unit_count`, `is_broken()` is `not obeys()`, `is_open()` is `obeys()`, `is_reachable()` is true, `foot()` is `middle`, `foot_radius()` is 0, `heart()` is `battle.field.on_ground(middle, 1.2)`, `aim()` is a random living soldier 0.9 above the ground
- Renamed: `Battle.pointed_part` to `pointed: Target`, `Shots.Volley.part` to `target`, `Signs.Ring.part` to `target`, `Signs.part_at()` and `Commander.part_at()` to `target_at() -> Target`
- `Regiment.target: Target`, `Regiment.attack(what: Target, which_limb := -1)`, `Commander.order_attack(regiments, target: Target, limb := -1)`, `Shots.volley(from, target: Target, limb, shooter, now, strength := 1.0)`, `Shots.call_star(target: Target, ...)`
- `Battle.targets() -> Array[Target]`: the parts of the giant, or later the enemies

- [ ] **Step 1: Write the failing test** `tests/test_target.gd`

```gdscript
func test_a_regiment_and_a_part_answer_the_same_questions(t) -> void:
	var b: Battle = t.battle()
	var part: Target = b.boss.part(&"DIAL")
	var men: Target = b.regiments[0]
	t.check(part.title() == "Dial" or part.title() == b.boss.part(&"DIAL").def.title, "the part has no title")
	t.check(men.title() == "Spear guard" and men.share() == 1.0 and men.is_open() and not men.is_broken(), "a fresh regiment is no target")
	t.check(men.foot(0).distance_to(b.regiments[0].middle) < 0.01, "it stands somewhere else")
	b.regiments[0].spirit.leadership = 0.0
	b.begin()
	b.tick(1.0 / 30.0)
	t.check(men.is_broken() and not men.is_open(), "one that runs still counts as whole")
	t.check(b.targets().size() == b.boss.parts.size(), "the parts are not the targets")
```

- [ ] **Step 2:** Import, run `-- target`. Expected: `SCRIPT ERROR`, `Target` is unknown
- [ ] **Step 3:** Write `Target` and change the files above. Code that needs numbers of a giant (`def.rear_harm`, `def.posture`, `guard_of`, `part_behind`) asks `is BossPart` first
- [ ] **Step 4:** Run all. Expected: 111 tests, 0 failed
- [ ] **Step 5:** `"$GODOT" --headless --path . -s tests/tune.gd -- STEADY 1 3` before and after the change prints the same three results apart from the milliseconds
- [ ] **Step 6:** Commit "Let orders and missiles aim at any target"

---

### Task 2: Two armies on one field

**Files:** Create `data/schema/army_def.gd`, `data/armies/grey_levy.tres`, `data/battles/meadow_army.tres`, the five `data/regiments/foe_*.tres`. Modify `data/schema/battle_def.gd`, `data/schema/regiment_def.gd`, `battle/battle.gd`, `regiments/regiment.gd`, `regiments/regiment_view.gd`, `effects/shots.gd:33`, `data/regiments/{lancers,bow_riders,guard_sarnai}.tres`, `tests/run.gd`, `tests/test_data.gd`. Test: `tests/test_armies.gd`

**Interfaces — produces:**

- `RegimentDef.mounted := false` (true in `lancers`, `bow_riders`, `guard_sarnai`, `foe_riders`) and `RegimentDef.advice := ""`: what helps against it
- `ArmyDef extends Resource`: `id: StringName`, `title`, `hint: String`, `first_level := 1`, `regiments: Array[RegimentDef]` (eight, in the order they join), `line_up(size: int, at: Vector2) -> Array[RegimentPlacement]`, `problems() -> PackedStringArray`
- `BattleDef.enemy: ArmyDef`, `enemy_size := 3`, `enemy_at := Vector2(0, -44)`, `problems()`: exactly one of `boss` and `enemy` is set
- `Regiment.hostile := false`, and a last parameter `is_hostile := false` in `Regiment.setup()`
- `Battle.enemies: Array[Regiment]`, `Battle.boss` may be null, `Battle.friends_of(r: Regiment) -> Array[Regiment]`, `Battle.foes_of(r: Regiment) -> Array[Regiment]`
- `Battle.focus(from: Vector2, hostile: bool) -> Vector2`: what a regiment of this side looks at and runs away from. The giant, or else the nearest foe that obeys, or else the nearest that lives, or else a point 10 ahead (south for an enemy, north for the player)
- In `tests/run.gd`: `army_battle(army: String, size: int, field_seed := 1) -> Battle`, and `skirmish(mine: Array, theirs: Array, gap := 40.0) -> Battle`. The second takes names of files in `data/regiments/`, puts the front ranks `gap` apart around the middle of the field, and lets no enemy commander think

**Rules:**

- `line_up`: spears, swords and hammers form the front row, at most four, 2.5 apart. More of them stand 12 behind. Bows stand 12 behind the last row on foot, riders beside the front row, one on each side in turn. Rows without anybody are left out. `at` is the middle of the front
- Enemies face south. `setup` for the player stays as it is
- Clothes of all `foe_*` files: `cloth = 20` (INK). The flag takes `Ramp.CRIMSON` when hostile
- Every use of `boss` in `battle.gd`, `regiment.gd` and `shots.gd` works without a giant. `_run()`, `rally()` and `order_point()` use `focus()`. Terror is 0, wind is 0
- `is_line_shut`, `friendly_fire`, `is_near_commander` and `_on_routed` look at friends of the regiment in question. `friendly_fire(area, by, hostile := false)` counts `killed_by_friends` only for the player, `_leave()` counts `fled` only for the player
- `_look_for_the_end()`: lost when none of the player's regiments obeys, won when there are enemies and none of them obeys
- An enemy that runs: "%s: they run!". One that rallies: "%s: they come back."

Start values of the enemy regiments (tuned in Task 10). What is not listed is copied from the file in brackets.

| File | Title | Copied from | Different |
|---|---|---|---|
| `foe_spears` | Enemy spears | `spear_guard` | `base_leadership` 72, formations: shieldwall |
| `foe_swords` | Enemy swords | `swordsmen` | `base_leadership` 74, formations: wedge |
| `foe_bows` | Enemy bows | `skirmishers` | `base_leadership` 66, formations: loose |
| `foe_riders` | Enemy riders | `lancers` | `base_leadership` 74, `mounted` |
| `foe_hammers` | Enemy hammers | `hammerers` | `base_leadership` 78, formations: none |

Advice, in this order: "Go around them: their spears point one way. Arrows help." / "Hold them with spears and hit them from the side." / "Riders reach them first. They are weak in melee." / "Stop them with braced spears. Keep your bows behind." / "Slow and heavy. Shoot them on the way, then go around."

The Grey Levy: hint "A bit of everything. Watch its riders.", `first_level` 1, order: spears, swords, bows, spears, riders, bows, swords, riders.

`meadow_army.tres` has land, seed, rules and army of `meadow_umberdial.tres`, with `enemy` the Grey Levy and `enemy_size` 8.

- [ ] **Step 1: Write the failing tests** `tests/test_armies.gd`

```gdscript
func test_a_battle_needs_no_giant(t) -> void:
	var b: Battle = t.army_battle("grey_levy", 3)
	t.check(b.boss == null and b.enemies.size() == 3 and b.regiments.size() == 10, "%d enemies" % b.enemies.size())
	b.begin()
	t.run(b, 5.0)
	t.check(b.fighting(), "it is over already")

func test_an_army_stands_in_order_at_every_size(t) -> void:
	for file in DirAccess.get_files_at("res://data/armies"):
		var army: ArmyDef = load("res://data/armies/" + file)
		t.check(army.problems().is_empty(), "%s: %s" % [file, ", ".join(army.problems())])
		for size in range(3, 9):
			var b: Battle = t.army_battle(army.id, size)
			var boxes: Array[Rect2] = []
			for r in b.enemies:
				var box := Rect2(r.soldiers.at(0, 0.0), Vector2.ZERO)
				for i in r.soldiers.count: box = box.expand(r.soldiers.at(i, 0.0))
				t.check(Rect2(-88, -88, 176, 176).encloses(box), "%s with %d: %s stands outside" % [army.id, size, r.def.id])
				t.check(r.placement.forward.y > 0.9, "%s looks away" % r.def.id)
				for other in boxes: t.check(not other.intersects(box), "%s with %d: two regiments overlap" % [army.id, size])
				boxes.append(box)
			b.free()

func test_the_battle_is_won_when_no_enemy_obeys(t) -> void:
	var b: Battle = t.skirmish(["spear_guard"], ["foe_spears", "foe_swords"])
	b.begin()
	b.enemies[0].spirit.leadership = 0.0
	b.tick(1.0 / 30.0)
	t.check(not b.over, "one of two is enough")
	b.enemies[1].spirit.leadership = 0.0
	b.tick(1.0 / 30.0)
	t.check(b.over and b.won, "it goes on")

func test_the_battle_is_lost_when_none_of_ours_obeys(t) -> void:
	var b: Battle = t.skirmish(["spear_guard"], ["foe_spears"])
	b.begin()
	b.regiments[0].spirit.leadership = 0.0
	b.tick(1.0 / 30.0)
	t.check(b.over and not b.won, "it goes on")

func test_each_side_runs_away_from_the_other_and_only_ours_are_counted(t) -> void:
	var b: Battle = t.skirmish(["spear_guard", "swordsmen"], ["foe_spears", "foe_swords"])
	b.begin()
	for r: Regiment in [b.regiments[0], b.enemies[0]]:
		r.spirit.rules = r.spirit.rules.duplicate()
		r.spirit.rules.recover_running = 0.0
		r.spirit.leadership = 0.0
	t.run(b, 3.0)
	t.check(b.regiments[0].middle.y > 26.0 and b.enemies[0].middle.y < -26.0, "they run to the enemy")
	t.until(b, func() -> bool: return not b.regiments[0].is_alive() and not b.enemies[0].is_alive())
	t.check(b.fled == 120, "%d fled" % b.fled)
```

And in `tests/test_data.gd`: every file in `data/battles/` has no problems; a regiment whose `sprite_row` is 5 or 13 is `mounted`, and no other; only `foe_*` files wear `Ramp.INK`, and each has an `advice`.

- [ ] **Step 2:** Run `-- armies`. Expected: it fails, `army_battle` does not exist
- [ ] **Step 3:** Write the schema, the data and the changes above
- [ ] **Step 4:** Run all. Expected: 0 failed
- [ ] **Step 5:** Commit "Put an enemy army on the field"

---

### Task 3: Melee between regiments

**Files:** Modify `regiments/regiment.gd`, `regiments/soldiers.gd`, `battle/battle.gd`, `data/schema/rules_def.gd`, `data/rules.tres`. Test: `tests/test_melee.gd`

**Interfaces — produces:**

- `Soldiers.nearest_to(points: PackedVector2Array, reach: float, now: float) -> PackedInt32Array`: for each point the nearest soldier on his feet within `reach`, or -1. Puts the soldiers into square cells as wide as `reach` and looks at 9 cells, because two loops of 120 men each cost too much
- `Regiment.take_blows(who: PackedInt32Array, each: float, piercing: float, by: Regiment) -> int`: harm to these soldiers, a number may come twice, -1 is skipped. Returns the dead
- `Regiment.armor_from(from: Vector2, melee: bool, piercing: float) -> float` and `Regiment.is_flank(from: Vector2) -> bool`: taken out of `suffer()`, which uses them, too, with `piercing` 0
- `Regiment.face_towards(from: Vector2) -> Vector2`: the way out of its front, rear or side, whichever `from` lies before. In its own frame, a side when `abs(x) / half width > abs(y) / half depth`
- `Battle.beside(me: Regiment, face: Vector2) -> float`: how far along the enemy's face this regiment stands from its middle. Friends that attack the same enemy at the same face share it from left to right, each as wide as its formation plus 2.5
- `RulesDef` group "Men against men": `melee_on_men := 0.5` (what a blow is worth), `melee_gap := 1.4` (between two front ranks), `brace_on_men := 3.0` (blows that each charging man gets back), and `problems()` wants all three above zero

**Rules:**

- Every regiment that does not run strikes every `STRIKE_EVERY` seconds at its target if one of its men reaches it, or else at the nearest foe that a man reaches. So it also strikes back without an order, on the march, and when it is a regiment of bows. Machines never do
- Each man in reach hits the soldier nearest to him. Worth of a blow: today's sum in `_melee()`, times `melee_on_men`, times `STRIKE_EVERY`. `anti_large_bonus` counts only when the enemy is `mounted`. A leader within reach + 2.5 adds `leader_might` blows on the nearest soldiers
- Harm to a man: `each * 100 / (100 + armor_from(...)) * _inspired(&"harm")`. Losses from the side cost courage `flank_shock` times, as in `suffer()`. Both functions share the code after the harm (shock, gaps, leader fell, wiped)
- The dead fall with `soldiers.throw()` within 1 unit, away from the enemy. The living are not thrown
- Charge: as today, at the first contact. If the enemy is braced and the charge comes from its front (not `is_flank`), each charging man in reach takes `(enemy melee_attack + anti_large_bonus if we are mounted) * brace * brace_on_men`
- `view.show_fight(enemy.middle, enemy.spread + melee_reach, true)` while it strikes, off when it stops
- `_chase()`: when the enemy regiment is broken, `halt()`

**Where it stands** (instead of `_close_in()` for a regiment as target):

```gdscript
func _face_up(foe: Regiment, fresh: bool) -> Placement:
	var files := form.default_files(count())
	var deep := 0.0 if form.shape == FormationDef.Shape.WEDGE else form.depth(files, count()) * 0.5 # a wedge goes right in
	var out := foe.face_towards(middle)
	var stand := foe.half_size_along(out) + battle.def.rules.melee_gap + deep
	var free := maxf(0.0, (middle - foe.middle).dot(out) - stand)
	if foe.target == self and foe.is_marching(): stand += free * 0.5 # both come: they meet halfway instead of running through each other
	var at := foe.middle + out * stand + out.orthogonal() * battle.beside(self, out)
	if not fresh and placement.middle.distance_to(at) < 1.6 and absf(placement.forward.angle_to(-out)) < 0.25: return null
	return Placement.new(form, at, -out, files)
```

`Regiment.half_size_along(way: Vector2) -> float` is half its depth or half its width, for a way that `face_towards()` returned.

- [ ] **Step 1: Write the failing tests** `tests/test_melee.gd`. `_health(r)` is the sum of `hp` above zero, `_clash(t, mine, theirs, seconds)` starts a `t.skirmish()` 20 apart in which both attack each other and runs it

```gdscript
func test_both_sides_lose_men(t) -> void:
	var b := _clash(t, "swordsmen", "foe_swords", 12.0)
	t.check(b.regiments[0].count() < 115 and b.enemies[0].count() < 115, "%d against %d" % [b.regiments[0].count(), b.enemies[0].count()])

func test_they_stop_front_to_front(t) -> void:
	var b := _clash(t, "spear_guard", "foe_spears", 6.0)
	var a := b.regiments[0]; var e := b.enemies[0]
	var gap := a.middle.distance_to(e.middle) - a.half_size_along(e.placement.forward) - e.half_size_along(e.placement.forward)
	t.check(gap > 0.0 and gap < 3.4, "their fronts are %.1f apart" % gap)

func test_a_regiment_without_an_order_strikes_back(t) -> void:
	for mine: String in ["swordsmen", "skirmishers"]:
		var b: Battle = t.skirmish([mine], ["foe_swords"], 20.0)
		b.begin()
		b.regiments[0]._reload = 1e6
		b.enemies[0].attack(b.regiments[0])
		t.run(b, 10.0)
		t.check(b.enemies[0].count() < 120, "%s do not strike back" % mine)

func test_harm_from_the_side_counts_more(t) -> void:
	var b: Battle = t.skirmish(["swordsmen"], ["foe_spears"])
	var e := b.enemies[0]
	var all := PackedInt32Array(range(e.count()))
	var cost := func(way: Vector2) -> Vector2:
		b.regiments[0].middle = e.middle + way * 10.0
		var hp := _health(e); var heart := e.spirit.leadership
		e.take_blows(all, 20.0, 0.0, b.regiments[0])
		return Vector2(hp - _health(e), heart - e.spirit.leadership)
	var front: Vector2 = cost.call(e.placement.forward)
	var flank: Vector2 = cost.call(e.placement.right())
	t.check(flank.x > front.x * 1.05, "front %.0f, side %.0f" % [front.x, flank.x])

func test_spears_beat_riders_and_riders_beat_bows(t) -> void:
	var first := _clash(t, "spear_guard", "foe_riders", 45.0)
	t.check(first.enemies[0].share() < first.regiments[0].share(), "the riders win against spears")
	var second := _clash(t, "lancers", "foe_bows", 45.0)
	t.check(second.enemies[0].share() < second.regiments[0].share(), "the bows win against riders")

func test_a_charge_into_a_braced_wall_costs_the_riders(t) -> void:
	var cost := {}
	for braced: bool in [false, true]:
		var b: Battle = t.skirmish(["lancers"], ["foe_spears"], 30.0)
		b.begin()
		if braced: b.enemies[0].move_to(b.enemies[0].in_formation(b.enemies[0].def.knows(&"shieldwall")))
		t.run(b, 6.0)
		t.check(b.enemies[0].is_braced() == braced, "wrong start")
		b.regiments[0].attack(b.enemies[0])
		t.until(b, func() -> bool: return b.regiments[0]._charge > 0.0, 20.0)
		cost[braced] = b.regiments[0].def.unit_count * b.regiments[0].def.hp_per_soldier - _health(b.regiments[0])
	t.check(cost[true] > cost[false] + 100.0, "%.0f and %.0f" % [cost[false], cost[true]])

func test_two_attackers_share_the_front(t) -> void: # Review Focus 2
	var b: Battle = t.skirmish(["spear_guard", "swordsmen"], ["foe_spears"])
	b.begin()
	for r in b.regiments: r.attack(b.enemies[0])
	t.until(b, func() -> bool: return b.regiments.all(func(r: Regiment) -> bool: return r.is_fighting()))
	t.run(b, 3.0)
	t.check(b.regiments[0].middle.distance_to(b.regiments[1].middle) > 12.0, "they stand %.1f apart" % b.regiments[0].middle.distance_to(b.regiments[1].middle))

func test_an_order_before_the_start_waits_for_the_start(t) -> void: # Review Focus 4
	var b: Battle = t.skirmish(["swordsmen"], ["foe_spears"])
	var before := b.regiments[0].soldiers.at(0, b.clock.now)
	(b.get_node("Commander") as Commander).order_attack(b.regiments, b.enemies[0])
	t.check(b.regiments[0].soldiers.at(0, b.clock.now).distance_to(before) < 0.01, "somebody moved")
	b.begin()
	t.run(b, 2.0)
	t.check(b.regiments[0].soldiers.at(0, b.clock.now).distance_to(before) > 3.0, "the order is lost")

func test_after_an_enemy_breaks_the_attackers_stop_and_obey(t) -> void:
	var b: Battle = t.skirmish(["swordsmen"], ["foe_spears", "foe_swords"], 20.0)
	b.begin()
	b.regiments[0].attack(b.enemies[0])
	t.run(b, 3.0)
	b.enemies[0].spirit.leadership = 0.0
	t.run(b, 1.0)
	t.check(b.regiments[0].order == Regiment.Order.HOLD, "it runs after them")
	b.regiments[0].attack(b.enemies[1])
	t.check(b.regiments[0].target == b.enemies[1], "it does not obey")
```

And `test_nearest_to_finds_the_same_man_as_a_plain_search`: 200 random points, compared with a loop over all soldiers, same distance to 0.001.

- [ ] **Step 2:** Run `-- melee`. Expected: it fails, `take_blows` does not exist
- [ ] **Step 3:** Write the functions and rules above
- [ ] **Step 4:** Run all. Expected: 0 failed. `test_formations`, `test_battle` and `tune.gd STEADY 1 3` show that giants are as before
- [ ] **Step 5:** Commit "Let regiments fight each other by hand"

---

### Task 4: Missiles against regiments

**Files:** Modify `effects/shots.gd`, `regiments/regiment.gd`, `data/schema/rules_def.gd`, `data/rules.tres`. Test: `tests/test_volleys.gd`

**Interfaces — produces:**

- `Shots.Volley` gets `hits: int`, `from: Vector2`, `hostile: bool`, `spots: PackedVector2Array` (where each hit of a machine lands; empty for bows)
- `Regiment.land(volley)`: for bows `hits` random soldiers on their feet get `power / hits * missiles_on_men` with armour and side from `volley.from`, without `melee_defense`. For machines each spot is a circle of `friendly_fire_radius` with `missile_damage * machines_on_men` through `suffer()`
- `RulesDef.missiles_on_men := 0.6`, `machines_on_men := 0.3`

**Rules:**

- In `_shoot()` a regiment without an order takes the nearest foe that obeys, in an army battle. Range and line of fire are checked as today
- A regiment does not shoot while it is in melee
- Strays and lines of fire hurt only friends of the shooter
- Regiments that run can still be hit by what is in the air. A dead one is skipped

- [ ] **Step 1: Write the failing tests** `tests/test_volleys.gd`

```gdscript
func test_bows_shoot_the_nearest_without_an_order(t) -> void:
	var b: Battle = t.skirmish(["skirmishers"], ["foe_swords"], 35.0)
	b.begin()
	t.run(b, 12.0)
	t.check(b.enemies[0].count() < 120 and b.regiments[0].count() == 100, "%d and %d" % [b.enemies[0].count(), b.regiments[0].count()])

func test_enemy_bows_shoot_at_us(t) -> void:
	var b: Battle = t.skirmish(["swordsmen"], ["foe_bows"], 35.0)
	b.begin()
	t.run(b, 12.0)
	t.check(b.regiments[0].count() < 120, "nobody was hit")

func test_a_machine_hurts_everybody_where_its_shot_lands(t) -> void:
	for id: String in ["ballista_battery", "trebuchet_battery"]:
		var b: Battle = t.skirmish([id], ["foe_spears"], 60.0)
		b.begin()
		t.run(b, 25.0)
		t.check(b.enemies[0].count() < 117, "%s: %d are left" % [id, b.enemies[0].count()])

func test_what_lands_too_late_hurts_nobody(t) -> void: # Review Focus 3
	var b: Battle = t.skirmish(["skirmishers"], ["foe_swords", "foe_spears"], 35.0)
	b.begin()
	t.until(b, func() -> bool: return not b.shots._flying.is_empty(), 10.0)
	var e := b.shots._flying[0].target as Regiment
	for i in e.soldiers.ranks: e.soldiers.vanish(i)
	e.soldiers.ranks.clear()
	var other: Regiment = b.enemies[0] if e == b.enemies[1] else b.enemies[1]
	b.regiments[0]._reload = 1e6
	t.run(b, 4.0)
	t.check(b.shots._flying.is_empty() and other.count() == 120, "it hit somebody else")
```

- [ ] **Step 2:** Run `-- volleys`. Expected: it fails, nobody is hit
- [ ] **Step 3:** Write it
- [ ] **Step 4:** Run all. Expected: 0 failed
- [ ] **Step 5:** Commit "Let missiles hit regiments"

---

### Task 5: Courage decides

**Files:** Modify `regiments/spirit.gd`, `regiments/regiment.gd`, `battle/battle.gd`. Test: add to `tests/test_armies.gd`

**Interfaces — produces:** a last parameter `calm := true` in `Spirit.feel()`: without calm nothing is recovered from the lack of terror. `Regiment.is_struck() -> bool`: blows hit it within the last `STRIKE_EVERY * 1.5` seconds.

**Rules:**

- Not calm: in a battle without a giant, while `is_fighting()` or `is_struck()`
- The first time an enemy regiment runs or is wiped out: `powers.gain(rules.resolve_for_part)`, and every regiment of the player takes heart by `rules.cheer`. The first time one of ours breaks, the enemies take heart in the same way. Only in army battles

- [ ] **Step 1: Write the failing tests**

```gdscript
func test_an_enemy_that_breaks_gives_resolve_and_heart_once(t) -> void:
	var b: Battle = t.skirmish(["spear_guard", "standard_bearers"], ["foe_spears", "foe_swords"], 70.0)
	b.begin()
	b.powers.resolve = 10.0
	b.regiments[0].spirit.leadership = 50.0
	b.enemies[0].spirit.leadership = 0.0
	b.tick(1.0 / 30.0)
	t.check(b.powers.resolve > 10.0 + b.def.rules.resolve_for_part - 0.1, "resolve is %.1f" % b.powers.resolve)
	t.check(b.regiments[0].spirit.leadership > 60.0, "it gives no heart")
	b.enemies[0].rally()
	b.powers.resolve = 10.0
	b.enemies[0].spirit.leadership = 0.0
	b.tick(1.0 / 30.0)
	t.check(b.powers.resolve < 11.0, "it pays twice")

func test_nobody_takes_heart_in_the_middle_of_a_melee(t) -> void:
	var s := Spirit.new(load("res://data/rules.tres"), 80.0, 1.0)
	s.leadership = 50.0
	s.feel(10.0, 0.0, false, 1.0, false)
	t.check(s.leadership == 50.0, "it recovers to %.0f" % s.leadership)
	s.feel(10.0, 0.0, false, 1.0)
	t.check(s.leadership > 60.0, "it does not recover in peace")

func test_a_melee_ends_with_somebody_running(t) -> void:
	var b: Battle = t.skirmish(["swordsmen"], ["foe_spears"], 20.0)
	b.begin()
	b.regiments[0].attack(b.enemies[0])
	b.enemies[0].attack(b.regiments[0])
	t.check(t.until(b, func() -> bool: return b.over, 120.0), "after two minutes they still stand there")
	t.check(b.regiments[0].count() + b.enemies[0].count() > 60, "they fought to the last man")
```

- [ ] **Step 2:** Run `-- armies`. Expected: the first two fail
- [ ] **Step 3:** Write it
- [ ] **Step 4:** Run all. Expected: 0 failed
- [ ] **Step 5:** Commit "Let courage decide battles between armies"

---

### Task 6: Commands of the heroes on an enemy regiment

**Files:** Modify `command/powers.gd`, `command/commander.gd:78-85`, `regiments/regiment.gd`, `effects/shots.gd`, `effects/effects.gd`, `battle/battle.gd`, `data/schema/power_def.gd`, seven files in `data/powers/`. Test: `tests/test_prey.gd`

**Interfaces — produces:**

- `Powers.prey(chosen: Array[Regiment]) -> Regiment`: the enemy that obeys and that the chosen regiments attack, or else the nearest one to the hero. Null in a battle against a giant
- `Powers.reaches_giant(p)` becomes `reaches_foe(p, chosen)`, `Powers.aim(chosen) -> Target`
- `Battle.show_power()` gets a last parameter `prey: Regiment = null`
- `Regiment.is_held()`, `is_blind()`, and a word for it in `doing()`: "Held", "Blind", "Slowed", "Exposed", as `Boss.plight()`
- `Effects.chain(foot: Callable, top: Callable, seconds)` and `fog(top: Callable, seconds)`: `foot` returns a `Vector2`, `top` a `Vector3`. For a regiment `middle`, and 3 above it
- `PowerDef.strike_harm := 0.0` (to a man in the middle of the circle) and `strike_radius := 0.0`; `problems()` wants both when `strikes > 0`. `falling_star`: 160 and 7. `sun_lance`: 110 and 5

**Rules:**

- **Holds**: it stops where it stands. `move_to()`, `attack()`, `_send()` and `_run()` move nobody while it holds. It still strikes and shoots. At the end it goes on with its order. If it lost courage meanwhile, it runs then: `_end_powers()` must also work for a regiment that runs, and `_leave()` must wait for the end
- **Blinds**: it does not shoot, and `attack()` does nothing
- **Slows**: `_pace()` times `slows`, and time for `_shoot()` and `_melee()` runs `slows` times as fast. A march under way changes its pace, as with `speed`
- **Exposes**: harm in `take_blows()`, `land()` and `suffer()` times `exposes`
- **Strikes**: after 0.9 seconds `suffer()` on a circle around the middle that the regiment has then, for **both** armies. If it has left the field, the star lands where it was last and hurts whoever stands there

New texts:

| File | Text |
|---|---|
| `chains` | Chains hold the giant or one enemy regiment for 7 seconds. A giant that flies is pulled down. |
| `falling_star` | A star strikes the part you attack, through almost any armour. On a regiment it hurts everybody near its middle, friends too. |
| `mist` | For 8 seconds the giant, or one enemy regiment, sees nobody. It does not shoot or begin an attack. |
| `root_snare` | Hold the giant or one enemy regiment for six seconds. Harm to it counts 15% more. |
| `slow_hour` | For 7 seconds time runs at half its pace for the giant or one enemy regiment. |
| `sun_lance` | Strike the giant for 2800 damage through armour. On a regiment it hurts everybody near its middle, friends too. |
| `weakness` | For 9 seconds everything does 30% more harm to the giant or one enemy regiment. |

The message "%s is too far from the giant." becomes "%s is too far from the enemy."

- [ ] **Step 1: Write the failing tests** `tests/test_prey.gd`. `_use(b, id)` sets `b.powers.known` to that one file, resolve to 100, and uses it. The army is `guard_caelum` and `swordsmen`, 30 away from `foe_swords`

```gdscript
func test_every_command_on_the_giant_also_works_on_a_regiment(t) -> void:
	for file in DirAccess.get_files_at("res://data/powers"):
		var p: PowerDef = load("res://data/powers/" + file)
		if p.reach != PowerDef.Reach.GIANT: continue
		var b := _fight(t)
		var hp := _health(b.enemies[0])
		t.check(_use(b, p.id), "%s cannot be used" % p.id)
		t.run(b, 1.2)
		var e := b.enemies[0]
		t.check(e.is_held() == p.holds and e.is_blind() == p.blinds, "%s: wrong state" % p.id)
		t.check(is_equal_approx(e._inspired(&"slows"), p.slows) and is_equal_approx(e._inspired(&"exposes"), p.exposes), "%s: wrong numbers" % p.id)
		if p.strikes > 0.0: t.check(_health(e) < hp - 500.0, "%s hurts nobody" % p.id)
		b.free()

func test_the_command_takes_the_regiment_that_is_attacked(t) -> void:
	var b: Battle = t.skirmish(["guard_caelum", "swordsmen"], ["foe_swords", "foe_spears"], 30.0)
	b.begin()
	b.regiments[1].attack(b.enemies[1])
	t.check(b.powers.prey([b.regiments[1]] as Array[Regiment]) == b.enemies[1], "the attacked one is not chosen")
	b.enemies[1].spirit.leadership = 0.0
	b.tick(1.0 / 30.0)
	t.check(b.powers.prey([b.regiments[1]] as Array[Regiment]) == b.enemies[0], "it takes one that runs")

func test_a_held_regiment_stays_and_then_goes_on(t) -> void:
	var b := _fight(t)
	var e := b.enemies[0]
	e.attack(b.regiments[1])
	t.run(b, 1.0)
	_use(b, &"chains")
	var at := e.middle
	t.run(b, 5.0)
	t.check(e.middle.distance_to(at) < 0.5, "it moved %.1f" % e.middle.distance_to(at))
	t.run(b, 5.0)
	t.check(e.middle.distance_to(at) > 2.0, "it stays for ever")

func test_a_held_regiment_that_breaks_does_not_vanish(t) -> void: # Review Focus 1
	var b: Battle = t.skirmish(["guard_caelum", "swordsmen"], ["foe_swords", "foe_spears"], 30.0)
	b.begin()
	var e := b.enemies[0]
	b.regiments[1].attack(e)
	b.commander.select([b.regiments[1]])
	_use(b, &"chains")
	e.spirit.leadership = 0.0
	t.run(b, 3.0)
	t.check(e.count() > 0 and e.ran_off == 0, "it is gone")
	var at := e.middle
	t.run(b, 6.0)
	t.check(e.middle.distance_to(at) > 4.0, "it never runs")

func test_a_blind_regiment_does_not_shoot(t) -> void:
	var b: Battle = t.skirmish(["guard_caelum"], ["foe_bows"], 35.0)
	b.begin()
	_use(b, &"mist")
	b.enemies[0]._reload = 0.0
	t.run(b, 5.0)
	t.check(b.shots._flying.all(func(v: Shots.Volley) -> bool: return not v.hostile), "it shoots")

func test_a_star_hurts_both_sides_and_survives_an_empty_field(t) -> void: # Review Focus 3
	var b := _fight(t)
	b.regiments[1].middle = b.enemies[0].middle
	_use(b, &"falling_star")
	for i in b.enemies[0].soldiers.ranks: b.enemies[0].soldiers.vanish(i)
	b.enemies[0].soldiers.ranks.clear()
	t.run(b, 1.5)
	t.check(b.shots._flying.is_empty(), "it never lands")
```

And `test_too_far_away_says_so`: 90 apart, `chains` cannot be used, resolve stays 100, and `order_power` says "too far from the enemy".

- [ ] **Step 2:** Run `-- prey`. Expected: it fails
- [ ] **Step 3:** Write it. `Battle` gets `@onready var commander: Commander = $Commander`
- [ ] **Step 4:** Run all. Expected: 0 failed. `test_heroes` and `test_giants` show that commands on giants are as before
- [ ] **Step 5:** Commit "Let commands work on an enemy regiment"

---

### Task 7: The enemy commander

**Files:** Create `command/enemy_commander.gd`. Modify `battle/battle.gd`, `data/schema/rules_def.gd`, `data/rules.tres`. Test: `tests/test_enemy.gd`

**Interfaces — produces:** `EnemyCommander extends RefCounted` with `_init(b: Battle)` and `tick(dt: float)`. `Battle.enemy_commander`, null against a giant and in `t.skirmish()`. It ticks after the giant and before the regiments, only while `fighting()`. `RulesDef` group "Enemy commander": `enemy_thinks := 1.0` (seconds), `enemy_step := 14.0` (how far the line goes at once), `enemy_engage := 24.0` (from here on each attacks), `enemy_sees_riders := 28.0`, `enemy_wing := 26.0` (how far riders keep to the side).

**Rules**, at each thought, in this order, only for enemies that obey and are not blind. No chance is used:

1. **Spears** that are not in melee and see a rider within `enemy_sees_riders` attack that one
2. **On foot** (spears, swords, hammers): if a foe is within `enemy_engage`, attack the nearest one that fewer than two others attack. Otherwise all who are still free go together: when none of them marches, `order_line` across their present middle, `enemy_step` further towards `battle.focus()`
3. **Bows** attack the nearest foe. The order itself keeps them at their range
4. **Riders** choose a prey: the nearest foe that shoots, or else the nearest that is in melee, or else the nearest. First they go to a point `enemy_wing` beside the prey, on the side where they are already, inside the field. Within 12 of it, or once the prey is within 20, they attack. When the prey breaks they choose again

An order is only given again when the target changed or the regiment stands idle. `Commander.order_attack` skips regiments whose target is on their own side.

- [ ] **Step 1: Write the failing tests** `tests/test_enemy.gd`. `_think(t, mine, theirs, gap)` is a skirmish with `b.enemy_commander = EnemyCommander.new(b)`, begun

```gdscript
func test_the_line_advances_together_and_attacks(t) -> void:
	var b := _think(t, ["spear_guard"], ["foe_spears", "foe_swords", "foe_spears"], 70.0)
	t.run(b, 6.0)
	var ys := b.enemies.map(func(r: Regiment) -> float: return r.middle.y)
	t.check(ys.min() > -36.0 and ys.max() - ys.min() < 6.0, "they stand at %s" % [ys])
	t.check(t.until(b, func() -> bool: return b.regiments[0].count() < 120, 60.0), "they never arrive")

func test_bows_stay_behind(t) -> void:
	var b := _think(t, ["spear_guard"], ["foe_spears", "foe_bows"], 60.0)
	t.until(b, func() -> bool: return b.enemies[0].is_fighting(), 60.0)
	t.check(b.enemies[1].middle.distance_to(b.regiments[0].middle) > 25.0, "the bows stand in front")

func test_riders_go_around_to_the_bows(t) -> void:
	var b := _think(t, ["spear_guard", "skirmishers"], ["foe_riders"], 60.0)
	b.regiments[1].move_to(Placement.new(b.regiments[1].form, Vector2(0, 52), Vector2(0, -1), 18))
	b.regiments[0].move_to(Placement.new(b.regiments[0].form, Vector2(0, 30), Vector2(0, -1), 20))
	var side := [0.0]
	t.until(b, func() -> bool:
		side[0] = maxf(side[0], absf(b.enemies[0].middle.x))
		return b.enemies[0].is_fighting(), 60.0)
	t.check(b.regiments[1].is_struck() and side[0] > 15.0, "they ride straight at %s" % b.enemies[0].target)

func test_spears_turn_to_riders(t) -> void:
	var b := _think(t, ["swordsmen", "lancers"], ["foe_spears"], 50.0)
	b.regiments[1].move_to(Placement.new(b.regiments[1].form, b.enemies[0].middle + Vector2(24, 4), Vector2(-1, 0), 13))
	t.until(b, func() -> bool: return b.enemies[0].target == b.regiments[1], 20.0)
	t.check(b.enemies[0].target == b.regiments[1], "they do not care")

func test_the_same_seed_gives_the_same_battle(t) -> void:
	var ends: Array[String] = []
	for k in 2:
		var b: Battle = t.army_battle("grey_levy", 5, 3)
		b.begin()
		t.run(b, 40.0)
		ends.append("%d %d" % [b.soldiers_left(), b.enemies.reduce(func(s: int, r: Regiment) -> int: return s + r.count(), 0)])
		b.free()
	t.check(ends[0] == ends[1], "%s" % [ends])

func test_it_comes_even_when_nobody_does_anything(t) -> void: # Review Focus 5
	for theirs: Array in [["foe_bows"], ["foe_riders", "foe_bows"], ["foe_spears", "foe_hammers"]]:
		var b := _think(t, ["swordsmen", "skirmishers"], theirs, 80.0)
		t.check(t.until(b, func() -> bool: return b.over, 300.0), "no end against %s" % [theirs])
		b.free()
```

- [ ] **Step 2:** Run `-- enemy`. Expected: it fails, `EnemyCommander` is unknown
- [ ] **Step 3:** Write it
- [ ] **Step 4:** Run all. Expected: 0 failed
- [ ] **Step 5:** Commit "Give the enemy army a commander"

---

### Task 8: A simulated player against armies

**Files:** Create `tests/skirmish.gd`, `tests/test_skirmish.gd`. Modify `tests/captain.gd`

**Interfaces — produces:** `Captain.think()` calls `_fight_army()` when `battle.enemies` is not empty. Script:

```sh
"$GODOT" --headless --path . -s tests/skirmish.gd -- grey_levy 3 0 STEADY 1 4 brannoc    # army, size, recruits, style, first seed, how many, hero
```

It builds the army of the player as `tests/duel.gd` does, with that number of recruits, and prints one line for each battle: won, lost or no end, seconds, men before and after, enemies left, how many regiments of each side ran, how many enemies came back, milliseconds a step.

**How each style plays:**

- PASSIVE gives no order. RUSH sends each regiment at its nearest enemy once, at the start
- STEADY, SLOW and LINES think as often as today. The front (spears, then swords) stands in one line 10 before the bows and machines, the hero 10 behind the front. Spears take the shieldwall and hold. Bows and machines shoot the nearest. Swords and hammers attack an enemy that already fights one of our regiments, from its side. Riders attack bows that nobody guards within 20, otherwise a regiment in melee from behind. If no enemy is within 60 for 10 seconds, the line goes 15 forward. Whoever is below 32 courage and not in melee goes back to the hero
- LINES does the same without formations
- Commands: those for the own army by today's rules in `_command()`, with "in melee" instead of "a blow is about to land". Commands on the enemy when three regiments are in melee, or resolve is above 90. A star or a lance only when none of ours is within its radius plus 4 of the middle

- [ ] **Step 1: Write the failing tests** `tests/test_skirmish.gd`

```gdscript
func test_playing_well_beats_an_army(t) -> void:
	var b: Battle = t.army_battle("grey_levy", 8, 2)
	var seconds := Captain.new(b, Captain.Style.STEADY).play()
	t.check(b.won and seconds > 60.0 and seconds < 240.0, "%s after %.0f s" % ["won" if b.won else "lost", seconds])

func test_rushing_at_an_army_costs_more(t) -> void:
	var left := {}
	for style: Captain.Style in [Captain.Style.STEADY, Captain.Style.RUSH]:
		var b: Battle = t.army_battle("grey_levy", 8, 2)
		Captain.new(b, style).play()
		left[style] = b.soldiers_left() if b.won else 0
		b.free()
	t.check(left[Captain.Style.STEADY] > left[Captain.Style.RUSH], "%s" % left)

func test_an_army_battle_always_ends(t) -> void: # Review Focus 5
	for style: Captain.Style in [Captain.Style.PASSIVE, Captain.Style.RUSH]:
		var b: Battle = t.army_battle("grey_levy", 3, 1)
		Captain.new(b, style).play(420.0)
		t.check(b.over, "%s has no end" % Captain.Style.keys()[style])
		b.free()

func test_two_armies_fit_into_a_frame(t) -> void:
	var b: Battle = t.army_battle("grey_levy", 8, 1)
	var captain := Captain.new(b, Captain.Style.RUSH)
	b.begin()
	captain.think()
	var began := Time.get_ticks_usec()
	for i in 1800: b.tick(1.0 / 60.0)
	var mean := (Time.get_ticks_usec() - began) / 1800.0 / 1000.0
	print("        two armies: %.2f ms a frame (processor only)" % mean)
	t.check(mean < 4.0, "%.2f ms a frame" % mean)
```

- [ ] **Step 2:** Run `-- skirmish`. Expected: it fails, the captain asks for a giant
- [ ] **Step 3:** Write it
- [ ] **Step 4:** Run all. If only the first two of these tests fail because of the numbers, change `melee_on_men`, `missiles_on_men` or the `foe_*` files now. The fine tuning is Task 10
- [ ] **Step 5:** Commit "Teach the simulated player to fight armies"

---

### Task 9: What the player sees

**Files:** Modify `ui/signs.gd`, `ui/hud.gd`, `ui/blueprint.gd`, `command/commander.gd`. Test: `tests/test_army_screen.gd`

**Interfaces:** consumes `Battle.targets()`, `Target.*`, `RegimentDef.advice`. `Commander.regiment_at(screen, among: Array[Regiment] = battle.regiments)`.

- **Signs**: a red ring (`Color(0.95, 0.27, 0.22)`) on each enemy that obeys, at 7.6 above its middle, filled by `share()`. Under it the two bars for courage and stamina, as for our own. A ring that is attacked or pointed at looks as on a giant. The name appears when the pointer is on it
- **Pointing**: `Commander.target_at()` returns the ring, or else the giant's stone, or else an enemy soldier within 16 pixels. The enemy under the pointer gets the pale outline. Clicks, boxes, number keys and Ctrl+A never choose an enemy
- **HUD top**: title of the army; no pips; the bar and the percent show the enemy men that still stand; condition "%d of %d stand". One sign for each enemy regiment (its title, percent of men, "gone" or "running" when broken). A click attacks it
- **Blueprint**: heading "/   Enemy army", one row for each enemy with its advice, and "%d men   /   %s   /   %d armour" with its courage word. The button and the footer say "part" only against a giant
- **Advice line**: `target.advice()` for what is under the pointer. Without one: "Right-drag draws the front line. Click a red ring to attack that regiment."
- **End**: "%s is beaten" with the title of the army. When lost: "%d of %d enemy regiments still stood."

- [ ] **Step 1: Write the failing tests** `tests/test_army_screen.gd`, with the input helpers of `test_input.gd`

```gdscript
func test_a_click_on_an_enemy_orders_the_attack(t) -> void:
	var b: Battle = t.army_battle("grey_levy", 3)
	var c: Commander = b.commander
	await t.process_frame
	await t.process_frame
	c.select([b.regiments[3]])
	_click(t, c.rig.camera.unproject_position(b.field.on_ground(b.enemies[0].middle, 7.6)))
	t.check(b.regiments[3].target == b.enemies[0], "the ring gave no order")
	c.select([b.regiments[4]])
	_click(t, _on_screen(b, b.enemies[1].soldiers.at(0, 0.0)), MOUSE_BUTTON_RIGHT)
	t.check(b.regiments[4].target == b.enemies[1], "a click on its men gave no order")

func test_nobody_can_choose_an_enemy(t) -> void:
	var b: Battle = t.army_battle("grey_levy", 3)
	await t.process_frame
	_click(t, _on_screen(b, b.enemies[0].middle))
	t.check(b.commander.selected.is_empty(), "a click chose an enemy")
	t.check(b.commander.regiments_in(Rect2(-4000, -4000, 8000, 8000)).all(func(r: Regiment) -> bool: return not r.hostile), "a box chose an enemy")

func test_the_screen_shows_the_army_from_start_to_end(t) -> void:
	var b: Battle = t.army_battle("grey_levy", 8)
	var hud: Hud = b.get_node("Hud")
	await t.process_frame
	t.check(hud.title.text == "The Grey Levy" and hud.parts.get_child_count() == 8, "%s, %d signs" % [hud.title.text, hud.parts.get_child_count()])
	hud.toggle_blueprint()
	b.begin()
	b.enemies[0].spirit.leadership = 0.0
	b.tick(1.0 / 30.0)
	await t.process_frame
	t.check("7 of 8" in hud.condition.text, hud.condition.text)
	for r in b.enemies: r.spirit.leadership = 0.0
	b.tick(1.0 / 30.0)
	await t.process_frame
	t.check(b.won, "it is not over")
```

- [ ] **Step 2:** Run `-- army_screen`. Expected: it fails
- [ ] **Step 3:** Write it. Eight signs need two rows: when there are more than five, put them into a `GridContainer` with four columns
- [ ] **Step 4:** Run all. Expected: 0 failed
- [ ] **Step 5:** Set `def` in `battle.tscn` to `meadow_army.tres` **for a look only**, start the scene with a window, and take pictures before the start, in melee and at the end. Check: dark enemies are easy to tell from ours in melee, red flags do not mislead beside Brannoc's hammerers, the eight signs do not cover the speed buttons, soldiers do not visibly run through each other. Set `def` back
- [ ] **Step 6:** Commit "Show enemy armies and let the player point at them"

---

### Task 10: Six armies and their balance

**Files:** Create five files in `data/armies/`. Modify the `foe_*` files, `data/rules.tres`, `tests/test_data.gd`

| File, title | Level | Hint | Order of joining |
|---|---|---|---|
| `spear_hedge`, The Spear Hedge | 1 | A wall of spears with bows behind it. | spears, spears, bows, spears, bows, spears, bows, swords |
| `long_gallop`, The Long Gallop | 2 | Many riders. They look for your bows. | riders, spears, riders, bows, riders, swords, riders, spears |
| `rain_company`, The Rain Company | 2 | More bows than anybody. Do not wait. | bows, spears, bows, swords, bows, bows, riders, spears |
| `quarry_hammers`, The Quarry Hammers | 3 | Heavy men who go through shields. | hammers, spears, hammers, bows, hammers, riders, swords, hammers |
| `last_muster`, The Last Muster | 3 | Everybody who can still walk. | swords, spears, bows, riders, hammers, bows, riders, hammers |

A quick web search on 2026-12-30 found no game with an army called Grey Levy, Spear Hedge, Long Gallop, Rain Company, Quarry Hammers or Last Muster. None of this is a trademark check.

- [ ] **Step 1:** Add to `tests/test_data.gd`: there are six armies with different ids, each has eight regiments, all of them `foe_*`, and hammers only stand in armies whose `first_level` is 3 or more. Run `-- data`. Expected: it fails, there is one army
- [ ] **Step 2:** Write the five files. Run `-- data` and `-- armies`. Expected: 0 failed
- [ ] **Step 3:** Measure with `tests/skirmish.gd`: every army at 3 regiments with 0 recruits, 5 with 2, and 8 with 5, for STEADY, RUSH and PASSIVE, 6 battles each, heroes in turn. Hammers and the Last Muster only at 5 and 8. Run four at a time
- [ ] **Step 4:** Change numbers until all of this holds, one kind of number at a time:

| | Aim |
|---|---|
| STEADY | wins at least 5 of 6 at each army and size, in 90 to 180 seconds on average |
| RUSH and PASSIVE | each lose at least 4 of 6 on average over all armies |
| LINES against STEADY | loses more men on average |
| No end | never |
| Enemies that come back | at least one in ten battles |

If enemies never come back, raise `recover_running` a little. This also changes battles against giants, so run `tests/tune.gd` for STEADY, LINES, RUSH and PASSIVE after it, 6 battles each, and compare with the numbers in `README.md`

- [ ] **Step 5:** Run all. Expected: 0 failed. Commit "Add six enemy armies and tune them". Put the table of results into the commit message

---

### Task 11: Documents and pull request

**Files:** Modify `README.md`, `ARCHITECTURE.md`, `AGENTS.md`, the spec (status line). Create `docs/army.jpg`

- [ ] **Step 1:** `README.md`: how to attack an enemy regiment, what decides an army battle, how to start `meadow_army.tres` alone, `tests/skirmish.gd`, the measured results. In "Limits": single men overlap in melee
- [ ] **Step 2:** `ARCHITECTURE.md`: `Target`, `Battle.enemies`, `EnemyCommander` in the order of one step, `ArmyDef` in the table of data files, how two regiments stand front to front
- [ ] **Step 3:** `AGENTS.md`: `battle.boss` may be null; `Battle.regiments` is only the player; after a change to `foe_*` or `data/armies/` run `tests/skirmish.gd` with the aims of Task 10; how to run the tests four at a time
- [ ] **Step 4:** Run all once more, and `tests/climb.gd -- STEADY 1 3 brannoc` to see that the climb still works. Expected: 0 failed, no `SCRIPT ERROR`
- [ ] **Step 5:** Commit "Explain army battles". Push the branch and open the pull request against `claude/umberdial`. Say what was tested, and that no real graphics card was measured
