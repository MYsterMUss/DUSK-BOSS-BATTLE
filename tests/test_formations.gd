extends RefCounted

const NAMES: Array[StringName] = [&"shieldwall", &"square", &"loose", &"wedge", &"firing_line"]


func _quiet(t) -> Battle:
	var b: Battle = t.battle()
	b.begin()
	b.boss.state = Boss.State.WAIT
	return b


func _form(id: String) -> FormationDef:
	return load("res://data/formations/%s.tres" % id)


func _one(r: Regiment) -> Array[Regiment]:
	return [r]


## One blow on the whole regiment. Returns the health it costs.
func _cost(b: Battle, r: Regiment, a: BossAttackDef, part: BossPart = null) -> float:
	var sum := func() -> float:
		var all := 0.0
		for hp in r.soldiers.hp: all += maxf(hp, 0.0)
		return all
	var before: float = sum.call()
	r.suffer(StrikeArea.circle(r.middle, 200.0), 40.0, 0.0, b.clock.now, a, part)
	return before - sum.call()


func test_every_formation_has_a_place_for_everybody(t) -> void:
	for file in DirAccess.get_files_at("res://data/formations"):
		var f: FormationDef = load("res://data/formations/" + file)
		t.check(f.problems().is_empty(), "%s: %s" % [file, ", ".join(f.problems())])
		for count: int in [1, 2, 6, 24, 99, 120, 121]:
			var files := f.default_files(count)
			var slots := f.slots(count, files)
			var near := INF
			for i in count: for j in i: near = minf(near, slots[i].distance_to(slots[j]))
			t.check(slots.size() == count and (count == 1 or near > 0.9), "%s with %d: %d places, %.2f apart" % [f.id, count, slots.size(), near])
			var sum := 0
			for n in f.rank_sizes(files, count): sum += n
			t.check(sum == count, "%s with %d: its ranks hold %d" % [f.id, count, sum])


func test_the_shapes_are_what_they_are_called(t) -> void:
	var wedge := _form("wedge").slots(120, _form("wedge").default_files(120))
	for i in range(1, 120): t.check(wedge[i].y < wedge[0].y and absf(wedge[i].x) <= (wedge[0].y - wedge[i].y) * 1.2, "the wedge has no point: %s" % wedge[i])
	var square := _form("square")
	var places := square.slots(120, square.default_files(120))
	var box := Rect2(places[0], Vector2.ZERO)
	for p in places: box = box.expand(p)
	t.check(box.size.x / box.size.y < 1.15 and box.size.y / box.size.x < 1.15, "the square is %s" % box.size)
	t.check(square.look(Vector2(-5, 1), 11).x < 0.0 and square.look(Vector2(1, -5), 11).y < 0.0, "the square does not look to all sides")
	var line := _form("firing_line")
	var files := line.default_files(100)
	var slots := line.slots(100, files)
	t.check(slots[0].y > slots[files / 2].y + 2.0 and slots[files - 1].y > slots[files / 2].y + 2.0, "the wings do not stand in front")
	t.check(line.look(slots[0], files).x > 0.1 and line.look(slots[files - 1], files).x < -0.1, "the wings do not look inwards")


func test_loose_ranks_halve_the_harm_and_a_square_fears_the_beam(t) -> void:
	var beam: BossAttackDef = load("res://data/bosses/umberdial/attack_beam.tres")
	var slam: BossAttackDef = load("res://data/bosses/umberdial/attack_slam.tres")
	var costs := {}
	for id: StringName in [&"line", &"loose", &"square"]:
		for a: BossAttackDef in [beam, slam]:
			var b := _quiet(t)
			var r := b.regiments[1]
			if id != &"line": (b.get_node("Commander") as Commander).order_formation(_one(r), id)
			t.run(b, 6.0)
			t.check(r.form.id == id, "it stands in %s" % r.form.id)
			# the same depth of the area for all, so only the formation counts
			costs[[id, a.id]] = _cost(b, r, a)
			b.free()
	for a: StringName in [&"beam", &"slam"]:
		var share: float = costs[[&"loose", a]] / costs[[&"line", a]]
		t.check(absf(share - 0.5) < 0.04, "loose ranks take %.2f of the %s" % [share, a])
	t.check(costs[[&"square", &"beam"]] > 1.3 * costs[[&"line", &"beam"]], "the square does not fear the beam")
	t.check(costs[[&"square", &"slam"]] < 0.8 * costs[[&"line", &"slam"]], "the square does not help against a slam")


func test_a_shieldwall_protects_its_front_and_not_its_back(t) -> void:
	var slam: BossAttackDef = load("res://data/bosses/umberdial/attack_slam.tres")
	var costs: Array[float] = []
	for turn: float in [0.0, PI]:
		var b := _quiet(t)
		var r := b.regiments[1]
		var way := (b.boss.flat - r.middle).normalized().rotated(turn)
		r.move_to(Placement.new(_form("shieldwall"), r.middle, way, 24))
		t.run(b, 9.0)
		costs.append(_cost(b, r, slam))
		b.free()
	t.check(costs[1] > 1.3 * costs[0], "front %.0f, back %.0f" % [costs[0], costs[1]])


func test_a_braced_square_keeps_its_feet_and_gives_the_blow_back(t) -> void:
	var stomp: BossAttackDef = load("res://data/bosses/umberdial/attack_stomp.tres")
	var thrown: Array[int] = []
	for id: StringName in [&"loose", &"square"]:
		var b := _quiet(t)
		var r := b.regiments[1]
		(b.get_node("Commander") as Commander).order_formation(_one(r), id)
		t.check(not r.is_braced(), "braced before it stands")
		t.run(b, 8.0)
		t.check(r.is_braced() == (id == &"square"), "%s: braced is %s" % [id, r.is_braced()])
		b.boss.state = Boss.State.ADVANCE
		var feet := b.boss.part(&"FEET")
		var before := feet.hp
		r.suffer(StrikeArea.circle(r.middle, 9.0), 10.0, 5.0, b.clock.now, stomp, feet)
		var n := 0
		for i in r.soldiers.count: if r.soldiers.mode(i) == Soldiers.Mode.THROWN: n += 1
		thrown.append(n)
		t.check((feet.hp < before) == (id == &"square"), "%s: the feet lose %.0f" % [id, before - feet.hp])
		if id == &"square":
			t.check(feet.posture < feet.def.posture, "it does not lose its balance")
			for i in 40: if not b.boss.is_down(): feet.jolt(1000.0, 0.0)
			t.check(b.boss.is_down() and feet.posture == feet.def.posture, "it never stumbles")
		b.free()
	t.check(thrown[1] * 3 < thrown[0], "thrown: %d loose, %d in the square" % [thrown[0], thrown[1]])


## The time a giant stays down is all that counts: five seconds from the order.
func test_a_wedge_does_more_than_a_line_while_the_giant_is_down(t) -> void:
	var dealt := {}
	for id: StringName in [&"line", &"wedge"]:
		var b: Battle = t.battle()
		b.begin()
		var r := b.regiments[4]
		var core := b.boss.part(&"CORE")
		b.boss.part(&"DIAL").hurt(1e6, 1.0)
		b.boss.def = b.boss.def.duplicate()
		b.boss.def.stagger_seconds = 60.0
		r.move_to(Placement.new(r.form if id == &"line" else r.def.knows(id), b.boss.flat + Vector2(0, 26), Vector2(0, -1), 20))
		t.run(b, 12.0)
		for other in b.regiments: if other != r: other.halt()
		for other in b.regiments: if other != r: other._reload = 1e6
		t.run(b, 2.0)
		var before := core.hp
		r.attack(core)
		var best := 0.0
		for i in 150:
			b.tick(1.0 / 30.0)
			best = maxf(best, r._charge)
		dealt[id] = before - core.hp
		t.check(best > 0.9, "%s: no charge" % id)
		t.run(b, 6.0)
		t.check(r._charge == 0.0, "the charge does not fade")
		b.free()
	t.check(dealt[&"wedge"] > 1.3 * dealt[&"line"], "line %.0f, wedge %.0f" % [dealt[&"line"], dealt[&"wedge"]])


func test_the_order_toggles_and_only_reaches_those_who_know_it(t) -> void:
	var b: Battle = t.battle()
	var c: Commander = b.get_node("Commander")
	c.order_formation(b.regiments, &"wedge")
	for r in b.regiments: t.check((r.form.id == &"wedge") == (r.def.knows(&"wedge") != null), "%s stands in %s" % [r.def.id, r.form.id])
	c.order_formation(b.regiments, &"wedge")
	t.check(b.regiments.all(func(r: Regiment) -> bool: return r.form == r.def.formation), "the second order does not end it")
	for id in NAMES: t.check(b.regiments.any(func(r: Regiment) -> bool: return r.def.knows(id) != null), "nobody knows %s" % id)
	c.order_line(_one(b.regiments[1]), Vector2(-10, -4), Vector2(10, -4))
	c.order_formation(_one(b.regiments[1]), &"square")
	for i in b.regiments[1].soldiers.count: t.check(b.regiments[1].soldiers.at(i, 0.0).y > b.def.deploy_from - 0.1, "somebody stands too far north")


func test_an_attack_goes_on_in_the_new_formation(t) -> void:
	var b := _quiet(t)
	var c: Commander = b.get_node("Commander")
	var r := b.regiments[1]
	c.order_attack(_one(r), b.boss.part(&"FEET"))
	c.order_formation(_one(r), &"square")
	t.check(r.order == Regiment.Order.ATTACK and r.form.id == &"square", "the attack ends")
	b.boss.state = Boss.State.WAIT
	t.run(b, 14.0)
	var edge := r.middle.distance_to(r.target.foot(r.limb)) - r.form.depth(r.placement.files, r.count()) * 0.5
	t.check(edge > 2.0 and edge < r.target.def.foot_radius + r.def.melee_reach, "its front stands %.1f from the leg" % edge)
	t.check(r.is_braced(), "it does not stand still")
