extends RefCounted
## How the enemy army is led.

func _think(t, mine: Array, theirs: Array, gap: float) -> Battle:
	var b: Battle = t.skirmish(mine, theirs, gap)
	b.enemy_commander = EnemyCommander.new(b)
	b.begin()
	return b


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


## Between two machines there is room for a man. He has to go to one of them.
func test_the_last_archer_reaches_the_last_two_machines(t) -> void:
	var b := _think(t, ["trebuchet_battery"], ["foe_bows"], 20.0)
	for r: Regiment in [b.regiments[0], b.enemies[0]]:
		for k in range(2 if r.def.crew > 0 else 1, r.count()): r.soldiers.hp[r.soldiers.ranks[k]] = 0.0
		r._gaps = true
	b.enemy_commander._only_bows = b.def.rules.enemy_patience
	t.check(t.until(b, func() -> bool: return b.over or b.enemies[0].is_fighting(), 60.0), "he stands between them and does nothing")
	b.free()
