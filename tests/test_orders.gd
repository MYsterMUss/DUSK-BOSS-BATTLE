extends RefCounted

func _some(b: Battle, numbers: Array) -> Array[Regiment]:
	var out: Array[Regiment] = []
	for n: int in numbers: out.append(b.regiments[n])
	return out


func test_a_drawn_line_becomes_the_front_rank(t) -> void:
	var b: Battle = t.battle()
	var a := Vector2(-12, 20)
	var c := Vector2(12, 14)
	var plan := Placement.along_line(_some(b, [0]), a, c)
	var p := plan[b.regiments[0]]
	var places := p.places(b.regiments[0].def, 120)
	t.check(places[0].distance_to(a) < 1.2, "the left end is %.1f away" % places[0].distance_to(a))
	t.check(places[p.files - 1].distance_to(c) < 1.2, "the right end is %.1f away" % places[p.files - 1].distance_to(c))
	t.check(p.forward.y < 0.0, "drawn from left to right, they must look away from the player")
	t.check(p.forward.is_equal_approx((c - a).normalized().rotated(-PI / 2)), "they do not look straight ahead")


func test_nobody_gets_the_place_of_somebody_else(t) -> void:
	var f: FormationDef = load("res://data/formations/line.tres")
	for count: int in [1, 7, 60, 120, 121]:
		for files: int in [f.clamp_files(1, count), f.default_files(count), f.clamp_files(999, count)]:
			var slots := f.slots(count, files)
			var near := INF
			for i in count: for j in i: near = minf(near, slots[i].distance_to(slots[j]))
			t.check(slots.size() == count and (count == 1 or near > 1.0), "%d soldiers in %d files: %.2f apart" % [count, files, near])
	var ring := Placement.around(Vector2.ZERO, Vector2(0, -1), 4.0, 2.0, 12).places(load("res://data/regiments/spear_guard.tres"), 120)
	var least := INF
	for i in 120: for j in i: least = minf(least, ring[i].distance_to(ring[j]))
	t.check(least > 0.9, "in a crescent they stand %.2f apart" % least)


func test_several_regiments_share_a_line_without_overlap(t) -> void:
	var b: Battle = t.battle()
	var plan := Placement.along_line(_some(b, [0, 1, 2]), Vector2(-45, 10), Vector2(45, 10))
	var ends: Array[Vector2] = []
	for r in plan:
		var xs := Array(plan[r].places(r.def, r.count())).map(func(p: Vector2) -> float: return p.x)
		ends.append(Vector2(xs.min(), xs.max()))
	ends.sort_custom(func(p: Vector2, q: Vector2) -> bool: return p.x < q.x)
	t.check(ends[0].y < ends[1].x and ends[1].y < ends[2].x, "they overlap: %s" % [ends])
	t.check(plan[b.regiments[0]].middle.x < plan[b.regiments[1]].middle.x, "they changed sides")


func test_marching_ends_on_the_places_that_were_shown(t) -> void:
	var b: Battle = t.battle()
	b.begin()
	b.boss.state = Boss.State.WAIT
	var r := b.regiments[1]
	var plan := Placement.along_line(_some(b, [1]), Vector2(10, 40), Vector2(40, 50))
	r.move_to(plan[r])
	t.check(r.is_marching(), "it does not march")
	t.run(b, 14.0)
	var places := plan[r].places(r.def, r.count())
	var worst := 0.0
	for k in places.size(): worst = maxf(worst, r.soldiers.at(r.soldiers.ranks[k], b.clock.now).distance_to(places[k]))
	t.check(worst < 0.05 and not r.is_marching(), "the last soldier is %.2f away" % worst)


func test_a_new_order_on_the_way_does_not_make_anybody_jump(t) -> void:
	var b: Battle = t.battle()
	b.begin()
	b.boss.state = Boss.State.WAIT
	var r := b.regiments[0]
	(b.get_node("Commander") as Commander).order_point(_some(b, [0]), Vector2(30, 40))
	t.run(b, 2.0)
	var before := PackedVector2Array()
	for i in r.soldiers.count: before.append(r.soldiers.at(i, b.clock.now))
	(b.get_node("Commander") as Commander).order_point(_some(b, [0]), Vector2(-40, 20))
	var jump := 0.0
	for i in r.soldiers.count: jump = maxf(jump, before[i].distance_to(r.soldiers.at(i, b.clock.now)))
	t.check(jump < 0.001, "somebody jumped %.2f" % jump)


func test_gaps_are_filled_from_the_rear(t) -> void:
	var b: Battle = t.battle()
	b.begin()
	b.boss.state = Boss.State.WAIT
	var r := b.regiments[0]
	for k in 10: r.soldiers.hp[r.soldiers.ranks[k]] = 0.0 # the left half of the front rank falls
	r._gaps = true
	t.run(b, 6.0)
	t.check(r.count() == 110, "%d are left" % r.count())
	var places := r.placement.places(r.def, 110)
	var worst := 0.0
	for k in 110: worst = maxf(worst, r.soldiers.at(r.soldiers.ranks[k], b.clock.now).distance_to(places[k]))
	t.check(worst < 0.2, "a place is empty: %.2f" % worst)


func test_before_the_battle_regiments_stand_where_they_are_put_but_not_too_far_north(t) -> void:
	var b: Battle = t.battle()
	var r := b.regiments[0]
	(b.get_node("Commander") as Commander).order_line(_some(b, [0]), Vector2(-10, -30), Vector2(10, -30))
	var north := INF
	for i in r.soldiers.count: north = minf(north, r.soldiers.at(i, b.clock.now).y)
	t.check(b.clock.now == 0.0 and not r.is_marching(), "it takes time")
	t.check(north >= b.def.deploy_from - 0.1, "somebody stands at %.1f" % north)
