extends RefCounted
## The two giants that ask for more than walking up to them: the Orrery flies, the Bastion marches on the camp.

func _meet(t, id: String, more: Array[String] = []) -> Battle:
	var run := RunState.begin(load("res://data/run/climb.tres"), 1)
	for r in more: run._join(load("res://data/regiments/%s.tres" % r))
	var way := run.routes()[0]
	way.foe = load("res://data/bosses/%s/%s.tres" % [id, id])
	var b: Battle = load("res://battle/battle.tscn").instantiate()
	b.def = run.battle_def(way)
	t.root.add_child(b)
	b.set_process(false)
	return b


func _only(b: Battle, r: Regiment) -> Array[Regiment]:
	return [r]


func _calm(b: Battle) -> void:
	b.boss.def.attacks = [] as Array[BossAttackDef]


func test_swords_reach_the_orrery_only_when_it_is_brought_down(t) -> void:
	var b := _meet(t, "orrery")
	b.begin()
	_calm(b)
	var wings := b.boss.part(&"WINGS")
	var core := b.boss.part(&"CORE")
	t.run(b, 1.0)
	t.check(not b.boss.is_low() and not wings.is_reachable(), "swords reach it in the air")
	t.check(b.boss.part(&"CORE").heart(0).y > 10.0, "it does not fly, its core is at %.1f" % core.heart(0).y)
	wings.hurt(1e9, 1.0)
	t.check(b.boss.is_down() and not core.is_reachable(), "it is reachable while it still falls")
	t.run(b, 2.0)
	t.check(core.is_reachable() and core.heart(0).y < 7.5, "it lies there, but its core is at %.1f" % core.heart(0).y)
	t.run(b, b.boss.def.stagger_seconds + 2.0)
	t.check(not b.boss.is_down() and core.is_reachable(), "without wings it must stay low")


func test_it_shows_where_it_falls_and_crushes_whoever_stays(t) -> void:
	var b := _meet(t, "orrery")
	var r := b.regiments[1]
	r.move_to(Placement.new(r.form, b.boss.flat, Vector2(0, -1), 20))
	for k in r.soldiers.count: r.soldiers.stand(k, b.boss.flat + Vector2(k % 11 - 5, k / 11 - 5) * 1.1, Vector2(0, -1))
	r._look_around()
	b.begin()
	_calm(b)
	b.boss.part(&"TALONS").hurt(1e9, 1.0)
	t.check(b.boss.telegraph().size() == 1 and b.boss.danger()[0].depth(b.boss.flat) == 1.0, "no mark on the ground")
	var health := func() -> float: return Array(r.soldiers.hp).reduce(func(sum: float, hp: float) -> float: return sum + maxf(hp, 0.0), 0.0)
	var before: float = health.call()
	t.run(b, b.boss.def.fall_seconds + 1.0)
	t.check(health.call() < before * 0.8, "nobody was hurt below it")
	t.check(b.boss.telegraph().is_empty(), "the mark stays")


func test_it_comes_down_when_nobody_can_shoot_any_more(t) -> void:
	var b := _meet(t, "orrery")
	b.begin()
	_calm(b)
	t.check(not b.boss.is_low(), "it is low already")
	for r in b.regiments: if r.def.is_ranged(): r.spirit.leadership = 0.0
	t.run(b, 0.5)
	t.check(b.boss.is_low() and b.boss.part(&"WINGS").is_reachable(), "an army without bows could never win")


func test_wind_scatters_arrows_but_not_bolts_or_the_feather(t) -> void:
	var b := _meet(t, "orrery")
	b.begin()
	_calm(b)
	var archers := b.regiments[2]
	var strays := func() -> float:
		var n := 0
		for i in 20:
			b.shots._flying.clear()
			var from := PackedVector3Array()
			for k in 100: from.append(b.field.on_ground(archers.middle, 1.6))
			b.shots.volley(from, b.boss.part(&"WINGS"), 0, archers, b.clock.now)
			n += b.shots._flying[0].danger.size()
		return n / 2000.0
	var windy: float = strays.call()
	t.check(absf(windy - archers.def.scatter - b.boss.def.wind) < 0.04, "%.2f go astray" % windy)
	(load("res://data/run/relics/orrery_feather.tres") as BoonDef).change(archers.def)
	t.check(strays.call() < 0.12, "the feather does not help")


func test_the_side_decides_what_a_blow_on_the_bastion_is_worth(t) -> void:
	var b := _meet(t, "bastion")
	b.begin()
	var kiln := b.boss.part(&"CORE")
	var front := b.boss.flat + b.boss.forward() * 20.0
	var back := b.boss.flat - b.boss.forward() * 20.0
	var flank := b.boss.flat + b.boss.forward().orthogonal() * 20.0
	t.check(kiln.side(front) == 0.1 and kiln.side(flank) == 1.0 and kiln.side(back) == 3.0, "%.1f %.1f %.1f" % [kiln.side(front), kiln.side(flank), kiln.side(back)])
	t.check(kiln.side(front, true) == 0.5, "stones from above must find the chimney")
	var hp := kiln.hp
	kiln.hurt(1000.0, 1.0, kiln.side(back))
	t.check(is_equal_approx(hp - kiln.hp, 3000.0), "it lost %.0f" % (hp - kiln.hp))
	b.boss.part(&"FACE").hurt(1e9, 1.0)
	t.check(kiln.side(front) == 1.0, "broken shutters still protect it")


func test_an_attack_on_the_kiln_leads_around_the_bastion(t) -> void:
	var b := _meet(t, "bastion", ["lancers"])
	b.begin()
	_calm(b)
	b.boss.def.walk_speed = 0.0
	var riders := b.regiments[5]
	var swords := b.regiments[1]
	(b.get_node("Commander") as Commander).order_attack([riders, swords] as Array[Regiment], b.boss.part(&"CORE"))
	var closest := INF
	var there := {}
	for i in 30 * 40:
		b.tick(1.0 / 30.0)
		for r: Regiment in [riders, swords]: if r.is_fighting() and not there.has(r): there[r] = b.clock.now
		if not there.has(riders): closest = minf(closest, riders.middle.distance_to(b.boss.flat))
	t.check(there.size() == 2, "%d of 2 regiments arrive" % there.size())
	for r: Regiment in [riders, swords]: t.check(b.boss.part(&"CORE").side(r.middle) == 3.0, "%s does not stand behind it" % r.def.id)
	t.check(there[riders] < there[swords] * 0.8, "riders need %.0f s, swords %.0f s" % [there[riders], there[swords]])
	t.check(closest > 8.0, "they ride through the stone: %.1f" % closest)


func test_the_bastion_reaches_the_camp_if_nobody_stops_it(t) -> void:
	var b := _meet(t, "bastion")
	b.begin()
	_calm(b)
	for r in b.regiments: r.move_to(Placement.new(r.form, Vector2(70, 40), Vector2(0, -1), 10))
	var from := b.boss.flat.distance_to(b.def.camp)
	t.check(t.until(b, func() -> bool: return b.over, 200.0), "it never arrives")
	t.check(not b.won and b.why == "The camp is lost" and b.regiments[0].count() == 120, "it ends with %s" % b.why)
	t.check(b.clock.now > 60.0 and from > 100.0, "it needs only %.0f s" % b.clock.now)


func test_a_braced_square_in_its_way_slows_the_march(t) -> void:
	var ways: Array[float] = []
	for braced: bool in [false, true]:
		var b := _meet(t, "bastion")
		_calm(b)
		b.boss.def.footfall_damage = 0.0
		for r in b.regiments: if r.def.id != &"spear_guard": r.move_to(Placement.new(r.form, Vector2(70, 40), Vector2(0, -1), 10))
		var spears := b.regiments[0]
		b.begin()
		b.boss.state = Boss.State.WAIT
		spears.move_to(Placement.new(spears.def.knows(&"square" if braced else &"line"), b.boss.flat + Vector2(0, 14), Vector2(0, -1), 11))
		t.run(b, 25.0)
		b.boss.wake()
		var from := b.boss.flat
		t.run(b, 6.0)
		t.check(b.boss.is_pinned == braced, "braced %s, pinned %s" % [braced, b.boss.is_pinned])
		ways.append(from.distance_to(b.boss.flat))
		b.free()
	t.check(ways[1] < ways[0] * 0.6, "free %.1f, pinned %.1f" % [ways[0], ways[1]])


func test_new_phases_bring_new_attacks_and_never_go_back(t) -> void:
	var b := _meet(t, "bastion")
	b.begin()
	var seen: Array[int] = []
	b.boss.phase_began.connect(func(n: int) -> void: seen.append(n))
	var allowed := func() -> Array: return b.boss.def.attacks.filter(func(a: BossAttackDef) -> bool: return a.from_phase <= b.boss.phase).map(func(a: BossAttackDef) -> StringName: return a.id)
	t.check(not &"vent" in allowed.call(), "it vents in the first phase")
	for share: float in [0.45, 0.2]:
		b.boss.part(&"CORE").hp = b.boss.part(&"CORE").def.hp * share
		t.run(b, 0.1)
	t.check(seen == ([2, 3] as Array[int]) and &"vent" in allowed.call(), "phases %s" % [seen])
	b.boss.part(&"CORE").hp = b.boss.part(&"CORE").def.hp
	t.run(b, 0.1)
	t.check(b.boss.phase == 3, "it calms down again")


func test_circles_that_fall_together_do_not_overlap(t) -> void:
	var b := _meet(t, "orrery")
	b.begin()
	var shards: BossAttackDef = b.boss.def.attacks[0]
	var most := 0
	for i in 40:
		var first := StrikeArea.circle(b.regiments[i % 5].middle, shards.radius)
		var others := b.boss._others(shards, first)
		most = maxi(most, others.size())
		others.append(first)
		for x in others: for y in others: if x != y: t.check(x.a.distance_to(y.a) >= shards.radius * 1.49, "two circles %.1f apart" % x.a.distance_to(y.a))
	t.check(most == shards.copies - 1, "at most %d circles" % (most + 1))


func test_a_beaten_giant_leaves_its_trophy_once(t) -> void:
	var def: RunDef = load("res://data/run/climb.tres")
	var run := RunState.begin(def, 5)
	run.level = 2
	var way := run.routes()[0]
	way.foe = load("res://data/bosses/orrery/orrery.tres")
	var b: Battle = load("res://battle/battle.tscn").instantiate()
	b.def = run.battle_def(way)
	t.root.add_child(b)
	b.set_process(false)
	b.begin()
	for p in b.boss.parts: if not p.def.vital: p.hurt(1e9, 1.0)
	b.boss.part(&"CORE").hurt(1e9, 1.0)
	run.after_battle(b, way)
	t.check(run.trophy == way.foe.relic and run.rewards().any(func(r: RunState.Reward) -> bool: return r.boon == way.foe.relic), "no trophy")
	var back := RunState.from_dict(def, JSON.parse_string(JSON.stringify(run.to_dict())))
	t.check(back.trophy == run.trophy and back.met == run.met, "the save forgets it")
	for r in run.rewards(): if r.boon == way.foe.relic: run.take(r)
	t.check(run.trophy == null and run.boons.has(way.foe.relic) and run.level == 3, "it was not taken")
	t.check(RunState.from_dict(def, JSON.parse_string(JSON.stringify(run.to_dict()))).boons.has(way.foe.relic), "a relic is lost when the run is loaded")


func test_new_foes_come_first_and_giants_not_too_early(t) -> void:
	var def: RunDef = load("res://data/run/climb.tres")
	var seen := {}
	for s in 60:
		var run := RunState.begin(def, s)
		for n in def.levels() - 1:
			run.level = n
			for way in run.routes():
				if way.foe == null: continue
				t.check(way.foe.first_level <= n + 1, "%s on level %d" % [way.foe.id, n + 1])
				seen[way.foe.id] = true
			var open := def.foes.filter(func(f: BossDef) -> bool: return f.first_level <= n + 1 and not f.id in run.met)
			if not open.is_empty(): t.check(not run.routes()[0].foe.id in run.met, "%s again, though others wait" % run.routes()[0].foe.id)
			run.met.append(run.routes()[0].foe.id)
	t.check(seen.size() == def.foes.size(), "only %s ever appear" % [seen.keys()])


func test_breaking_the_jaw_or_pods_cancels_the_ranged_attack(t) -> void:
	for id in ["maw", "briar"]:
		var b := _meet(t, id)
		b.begin()
		var boss := b.boss
		var guard := boss.part(&"SHELL" if id == "maw" else &"WARDS")
		var core := boss.part(&"CORE")
		t.check(not core.is_open() and guard.is_reachable(), "%s starts unguarded" % id)
		boss.flat = b.regiments[0].middle - Vector2(0, 22)
		for a in boss.def.attacks:
			boss._ready_at[a.id] = 0.0 if a.needs_part == guard.def.id else INF
		t.check(boss._choose(), "%s cannot attack at range" % id)
		if boss.attack:
			t.check(boss.attack.needs_part == guard.def.id, "wrong part for %s" % id)
			t.check(boss.marks().size() == (2 if id == "maw" else 1), "%s has the wrong warnings" % id)
			t.run(b, boss.attack.windup * 0.5)
			guard.hurt(1e9, 1.0)
			t.check(boss.marks().is_empty() and core.is_open(), "%s still threatens the army" % id)
			boss._ready_at[boss.attack.id] = 0.0
			t.check(not boss._choose(), "%s attacked without its guard" % id)
		b.free()
