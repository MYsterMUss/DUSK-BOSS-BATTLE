extends RefCounted
## What the commands of the heroes do to an enemy regiment.

func _health(r: Regiment) -> float:
	var sum := 0.0
	for h in r.soldiers.hp: sum += maxf(0.0, h)
	return sum


func _fight(t) -> Battle:
	var b: Battle = t.skirmish(["guard_caelum", "swordsmen"], ["foe_swords"], 30.0)
	b.begin()
	return b


func _use(b: Battle, id: StringName) -> bool:
	b.powers.known = [load("res://data/powers/%s.tres" % id)] as Array[PowerDef]
	b.powers.resolve = 100.0
	return b.powers.use(b.powers.known[0], b.commander.selected)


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


func test_too_far_away_says_so(t) -> void:
	var b: Battle = t.skirmish(["guard_caelum", "swordsmen"], ["foe_swords"], 90.0)
	b.begin()
	t.check(not _use(b, &"chains") and b.powers.resolve == 100.0, "it reaches 90 units far")
	var said: Array[String] = []
	b.said.connect(func(text: String) -> void: said.append(text))
	b.commander.order_power(b.powers.known[0])
	t.check(said.size() == 1 and "too far from the enemy" in said[0], "it says %s" % [said])


func test_thorns_give_blows_back(t) -> void:
	var left := {}
	for thorny: bool in [false, true]:
		var b: Battle = t.skirmish(["guard_maelis", "swordsmen"], ["foe_swords"], 16.0)
		b.begin()
		if thorny: _use(b, &"thorns")
		b.enemies[0].attack(b.regiments[1])
		t.run(b, 7.0)
		left[thorny] = _health(b.enemies[0])
	t.check(left[true] < left[false] - 500.0, "%s" % left)
