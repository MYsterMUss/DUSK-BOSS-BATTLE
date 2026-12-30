extends RefCounted
## Regiments that fight each other by hand.

func _health(r: Regiment) -> float:
	var sum := 0.0
	for h in r.soldiers.hp: sum += maxf(0.0, h)
	return sum


func _clash(t, mine: String, theirs: String, seconds: float) -> Battle:
	var b: Battle = t.skirmish([mine], [theirs], 20.0)
	b.begin()
	b.regiments[0].attack(b.enemies[0])
	b.enemies[0].attack(b.regiments[0])
	t.run(b, seconds)
	return b


func test_nearest_to_finds_the_same_man_as_a_plain_search(t) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 7
	var s := Soldiers.new(120, 100.0, random)
	for i in 120: s.stand(i, Vector2(random.randf_range(-12, 12), random.randf_range(-6, 6)), Vector2(0, 1))
	for i in range(0, 120, 9): s.hp[i] = 0.0
	var points := PackedVector2Array()
	for k in 200: points.append(Vector2(random.randf_range(-16, 16), random.randf_range(-10, 10)))
	var found := s.nearest_to(points, 2.0, 0.0)
	for k in 200:
		var best := INF
		for i in 120: if s.is_up(i): best = minf(best, points[k].distance_to(s.at(i, 0.0)))
		if best > 2.0: t.check(found[k] == -1, "point %d finds a man who is too far away" % k)
		else: t.check(found[k] >= 0 and absf(points[k].distance_to(s.at(found[k], 0.0)) - best) < 0.001, "point %d finds the wrong man" % k)


func test_both_sides_lose_men(t) -> void:
	var b := _clash(t, "swordsmen", "foe_swords", 12.0)
	t.check(b.regiments[0].count() < 115 and b.enemies[0].count() < 115, "%d against %d" % [b.regiments[0].count(), b.enemies[0].count()])


func test_they_stop_front_to_front(t) -> void:
	var b := _clash(t, "spear_guard", "foe_spears", 6.0)
	var a := b.regiments[0]; var e := b.enemies[0]
	var gap := a.middle.distance_to(e.middle) - a.half_size_along(e.placement.forward) - e.half_size_along(e.placement.forward)
	t.check(gap > 0.0 and gap < 3.4, "their fronts are %.1f apart" % gap)


## The last men of a regiment stand in fewer ranks than a full one, and not all ranks are full.
func test_regiments_with_few_men_left_still_reach_each_other(t) -> void:
	for theirs: String in ["foe_bows", "foe_swords", "foe_spears"]:
		for left: Vector2i in [Vector2i(6, 28), Vector2i(21, 18), Vector2i(12, 46), Vector2i(30, 16)]:
			var b: Battle = t.skirmish(["swordsmen"], [theirs], 20.0)
			b.begin()
			for side in 2:
				var r: Regiment = [b.regiments, b.enemies][side][0]
				for k in range(left[side], r.count()): r.soldiers.hp[r.soldiers.ranks[k]] = 0.0
				r._gaps = true
			t.run(b, 3.0)
			b.regiments[0].attack(b.enemies[0])
			t.check(t.until(b, b.enemies[0].is_struck, 12.0), "%d swordsmen stand before %d %s and do nothing" % [left.x, left.y, theirs])
			b.free()


## At the edge of the field nobody can stand in full ranks, so the shape of a regiment does not say where its men are.
func test_an_enemy_pressed_against_the_edge_is_reached(t) -> void:
	for mine: String in ["swordsmen", "lancers", "hammerers"]:
		for corner: Vector2 in [Vector2(-88, -88), Vector2(-88, -40), Vector2(0, -90)]:
			var b: Battle = t.skirmish([mine], ["foe_spears"], 20.0)
			var e := b.enemies[0]
			e.move_to(Placement.new(e.form, corner, Vector2(1, 0), 15))
			b.regiments[0].move_to(Placement.new(b.regiments[0].form, corner * 0.7, Vector2(-1, 0), 15))
			b.begin()
			b.regiments[0].attack(e)
			t.check(t.until(b, e.is_struck, 20.0), "%s stand before men at %s and do nothing" % [mine, corner])
			b.free()


func test_a_regiment_without_an_order_strikes_back(t) -> void:
	for mine: String in ["swordsmen", "skirmishers"]:
		var b: Battle = t.skirmish([mine], ["foe_swords"], 20.0)
		b.begin()
		b.regiments[0]._reload = 1e6
		b.enemies[0].attack(b.regiments[0])
		var before := _health(b.enemies[0])
		t.run(b, 10.0)
		t.check(_health(b.enemies[0]) < before, "%s do not strike back" % mine)


func test_harm_from_the_side_counts_more(t) -> void:
	var b: Battle = t.skirmish(["swordsmen"], ["foe_spears"])
	var e := b.enemies[0]
	var all := PackedInt32Array(range(e.count()))
	var cost := func(way: Vector2) -> Vector2:
		b.regiments[0].middle = e.middle + way * 10.0
		var hp := _health(e); var heart := e.spirit.leadership
		for k in 10: e.take_blows(all, 2.0, 0.0, b.regiments[0])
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
