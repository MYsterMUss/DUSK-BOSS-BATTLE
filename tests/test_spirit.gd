extends RefCounted

func _quiet(t) -> Battle: # a battle in which the boss does nothing
	var b: Battle = t.battle()
	b.begin()
	b.boss.state = Boss.State.WAIT
	return b


func _spirit() -> Spirit:
	return Spirit.new(load("res://data/rules.tres"), 80.0, 1.0)


func test_courage_and_fatigue_change_at_the_steps_of_the_rules(t) -> void:
	var s := _spirit()
	for pair: Array in [[100.0, Spirit.Courage.STEADY], [70.0, Spirit.Courage.STEADY], [69.9, Spirit.Courage.SHAKEN], [40.0, Spirit.Courage.SHAKEN], [39.0, Spirit.Courage.WAVERING], [15.0, Spirit.Courage.WAVERING], [14.0, Spirit.Courage.ROUTING]]:
		s.leadership = pair[0]
		t.check(s.courage() == pair[1], "leadership %.1f is %s" % [pair[0], Spirit.COURAGE[s.courage()]])
	s.leadership = 50.0
	t.check(is_equal_approx(s.attack(), 0.9) and s.reload() > 1.0, "shaken men must fight worse")
	var speed := s.speed()
	var defense := s.defense()
	s.stamina = 5.0
	t.check(s.fatigue() == Spirit.Fatigue.EXHAUSTED and s.speed() < speed and s.defense() < defense and s.reload() > 1.1, "exhausted men must be slower and weaker")


func test_terror_wears_down_and_a_commander_shelters(t) -> void:
	var alone := _spirit()
	var led := _spirit()
	for i in 20:
		alone.feel(1.0, 1.2, false, 1.0)
		led.feel(1.0, 1.2, true, 1.0)
	t.check(alone.leadership < 60.0, "alone it is still at %.0f" % alone.leadership)
	t.check(led.leadership > 75.0, "with a commander it falls to %.0f" % led.leadership)
	var b: Battle = t.battle()
	t.check(b.boss.terror_at(b.boss.flat) == 0.0, "terror before the battle")
	b.begin()
	t.check(b.boss.terror_at(b.boss.flat) > b.boss.terror_at(b.boss.flat + Vector2(20, 0)) and b.boss.terror_at(b.boss.flat + Vector2(60, 0)) == 0.0, "terror must fade with the distance")
	b.boss.stagger()
	t.check(b.boss.terror_at(b.boss.flat) == 0.0, "nobody fears it while it is down")


func test_nobody_recovers_above_what_he_had_and_losses_leave_a_mark(t) -> void:
	var s := _spirit()
	s.leadership = 50.0
	for i in 200: s.feel(1.0, 0.0, false, 1.0)
	t.check(is_equal_approx(s.leadership, 80.0), "it recovers to %.0f" % s.leadership)
	s.leadership = 50.0
	for i in 200: s.feel(1.0, 0.0, false, 0.5)
	t.check(s.leadership < 70.0, "half a regiment is as brave as a whole one")


func test_marching_and_climbing_tire_and_standing_rests(t) -> void:
	var b := _quiet(t)
	var r := b.regiments[0]
	(b.get_node("Commander") as Commander).order_point([r] as Array[Regiment], Vector2(40, 60))
	t.run(b, 8.0)
	var tired := r.spirit.stamina
	t.check(tired < 96.0, "after 8 seconds of marching it has %.0f" % tired)
	r.halt()
	t.run(b, 8.0)
	t.check(r.spirit.stamina > tired, "it does not rest")
	var s := _spirit()
	s.tire(1.0, 1.0, false, 3.0)
	var flat := _spirit()
	flat.tire(1.0, 1.0, false, 0.0)
	t.check(s.stamina < flat.stamina - 3.0, "a hill costs nothing")


func test_a_broken_regiment_runs_ignores_orders_and_leaves_the_field(t) -> void:
	var b := _quiet(t)
	b.regiments[9].move_to(Placement.new(b.regiments[9].form, Vector2(80, 80), Vector2(0, -1), 8)) # the standard is far away
	var c: Commander = b.get_node("Commander")
	var r := b.regiments[0]
	c.select([r])
	var before := r.middle.distance_to(b.boss.flat)
	r.spirit.leadership = 0.0
	t.run(b, 2.0)
	t.check(r.order == Regiment.Order.ROUT and not r.obeys(), "it stays")
	c.order_attack([r] as Array[Regiment], b.boss.part(&"FEET"))
	c.order_point([r] as Array[Regiment], b.boss.flat)
	r.move_to(Placement.new(r.form, b.boss.flat, Vector2(0, -1), 20))
	t.check(r.order == Regiment.Order.ROUT and r.target == null, "it obeys while it runs")
	await t.process_frame
	t.check(not r in c.selected, "it is still selected")
	t.check(r.middle.distance_to(b.boss.flat) > before + 4.0, "it does not run away from the boss")
	var men := r.count()
	r.spirit.rules = r.spirit.rules.duplicate()
	r.spirit.rules.recover_running = 0.0 # nothing gives it heart
	t.check(t.until(b, func() -> bool: return not r.is_alive(), 60.0), "it never leaves")
	t.check(b.fled == men and not b.over, "%d of %d fled" % [b.fled, men])


func test_a_commander_rallies_those_who_run(t) -> void:
	var b := _quiet(t)
	var r := b.regiments[4]
	var men := r.count()
	r.spirit.leadership = 5.0
	t.run(b, 0.2)
	t.check(r.order == Regiment.Order.ROUT, "it does not run")
	var standard := b.regiments[9]
	t.check(standard.def.aura_radius > 0.0, "regiment 10 is no commander")
	for i in 30 * 40: # the standard follows them
		if i % 15 == 0: standard.move_to(Placement.new(standard.form, r.middle, Vector2(0, -1), 8))
		b.tick(1.0 / 30.0)
		if r.obeys(): break
	t.check(r.obeys() and r.count() == men, "it was not rallied")
	(b.get_node("Commander") as Commander).order_attack([r] as Array[Regiment], b.boss.part(&"FEET"))
	t.check(r.order == Regiment.Order.ATTACK, "after the rally it does not obey")


func test_a_rout_frightens_neighbours_and_a_broken_part_gives_heart(t) -> void:
	var b := _quiet(t)
	var near := b.regiments[3]
	var far := b.regiments[6]
	b.regiments[0].spirit.leadership = 0.0
	b.tick(1.0 / 30.0)
	t.check(near.spirit.leadership < near.def.base_leadership - 5.0, "the neighbours do not care")
	t.check(far.spirit.leadership > far.def.base_leadership - 1.0, "it frightens those who are far away")
	b.boss.state = Boss.State.ADVANCE
	var before := near.spirit.leadership
	b.boss.part(&"WEIGHTS").hurt(1e6, 1.0)
	t.check(near.spirit.leadership > before + 5.0, "a broken part gives no heart")


func test_the_battle_is_lost_when_nobody_obeys_any_more(t) -> void:
	var b := _quiet(t)
	for r in b.regiments: r.spirit.leadership = 0.0
	t.run(b, 0.2)
	t.check(b.over and not b.won and b.soldiers_left() > 500, "it goes on")


func test_a_beam_shakes_more_than_a_blow(t) -> void:
	var b := _quiet(t)
	var beam: BossAttackDef = load("res://data/bosses/umberdial/attack_beam.tres")
	var stomp: BossAttackDef = load("res://data/bosses/umberdial/attack_stomp.tres")
	var hit := func(r: Regiment, a: BossAttackDef) -> float:
		var before := r.spirit.leadership
		r.suffer(StrikeArea.circle(r.middle, 40.0), 1.0, 0.0, b.clock.now, a)
		return before - r.spirit.leadership
	t.check(hit.call(b.regiments[0], beam) > 2.0 * hit.call(b.regiments[1], stomp), "a beam must frighten more")
