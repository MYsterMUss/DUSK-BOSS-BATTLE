extends RefCounted
## Two armies on one field: where they stand, who runs where, and how it ends.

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
