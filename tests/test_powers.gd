extends RefCounted
## The commands of the standard bearers.

func _fight(t) -> Battle:
	var b: Battle = t.battle()
	b.begin()
	b.boss.state = Boss.State.WAIT
	b.powers.resolve = 100.0
	return b


func _power(b: Battle, id: StringName) -> PowerDef:
	for p in b.powers.known: if p.id == id: return p
	return null


func test_every_command_costs_resolve_and_needs_the_standard(t) -> void:
	var b := _fight(t)
	for p in b.powers.known:
		b.powers.resolve = p.cost - 1.0
		t.check(not b.powers.use(p, b.regiments), "%s works without enough resolve" % p.id)
		b.powers.resolve = 100.0
		t.check(b.powers.use(p, b.regiments) and is_equal_approx(b.powers.resolve, 100.0 - p.cost), "%s cannot be used" % p.id)
	b.regiments[9].spirit.leadership = 0.0
	b.tick(1.0 / 30.0)
	b.powers.resolve = 100.0
	t.check(b.powers.bearer() == null and b.powers.known.all(func(p: PowerDef) -> bool: return not b.powers.can(p, b.regiments)), "commands without a standard")


func test_resolve_grows_with_time_and_with_every_broken_part(t) -> void:
	var b := _fight(t)
	b.powers.resolve = 10.0
	t.run(b, 5.0)
	var after := b.powers.resolve
	t.check(absf(after - 10.0 - 5.0 * b.def.rules.resolve_grows) < 0.2, "after 5 seconds %.1f" % after)
	b.boss.state = Boss.State.ADVANCE
	b.boss.part(&"WEIGHTS").hurt(1e9, 1.0)
	t.check(b.powers.resolve >= after + b.def.rules.resolve_for_part - 0.1, "a broken part gives nothing")
	b.powers.gain(1000.0)
	t.check(b.powers.resolve == Powers.MOST, "it grows beyond its limit")


func test_rally_brings_back_who_runs_but_only_near_the_standard(t) -> void:
	var b := _fight(t)
	var near := b.regiments[3]
	var far := b.regiments[5]
	far.move_to(Placement.new(far.form, Vector2(-80, 70), Vector2(0, -1), 20))
	t.run(b, 14.0)
	b.powers.resolve = 100.0
	for r: Regiment in [near, far]: r.spirit.leadership = 0.0
	b.tick(1.0 / 30.0)
	t.check(not near.obeys() and not far.obeys(), "they do not run")
	b.powers.use(_power(b, &"rally"), [])
	t.check(near.obeys() and near.spirit.leadership >= b.def.rules.rally_at, "it does not come back")
	t.check(not far.obeys(), "it is heard across the whole field")


func test_hold_fast_protects_for_its_time_and_no_longer(t) -> void:
	var b := _fight(t)
	var stomp: BossAttackDef = load("res://data/bosses/umberdial/attack_stomp.tres")
	var hold := _power(b, &"hold_fast")
	var r := b.regiments[3]
	var cost := func() -> float:
		var before: float = Array(r.soldiers.hp).reduce(func(s: float, hp: float) -> float: return s + maxf(hp, 0.0), 0.0)
		r.suffer(StrikeArea.circle(r.middle, 200.0), 20.0, 0.0, b.clock.now, stomp)
		return before - Array(r.soldiers.hp).reduce(func(s: float, hp: float) -> float: return s + maxf(hp, 0.0), 0.0)
	var plain: float = cost.call()
	t.check(b.powers.use(hold, []), "it cannot be used")
	t.check(absf(cost.call() / plain - hold.harm) < 0.02, "it lets through %.2f" % (cost.call() / plain))
	t.run(b, hold.seconds + 0.2)
	t.check(absf(cost.call() / plain - 1.0) < 0.05, "it still works after its time")


func test_second_wind_is_for_the_chosen_and_loose_for_everybody_who_shoots(t) -> void:
	var b := _fight(t)
	for r in b.regiments: r.spirit.stamina = 20.0
	b.powers.use(_power(b, &"second_wind"), [b.regiments[0]] as Array[Regiment])
	t.check(b.regiments[0].spirit.stamina > 70.0 and b.regiments[1].spirit.stamina < 21.0, "%.0f and %.0f" % [b.regiments[0].spirit.stamina, b.regiments[1].spirit.stamina])
	t.check(b.regiments[0]._strength() > 1.0 and b.regiments[1]._strength() == 1.0, "the wrong ones hit harder")
	b.powers.resolve = 100.0
	for r in b.regiments: r._reload = 50.0
	b.shots._flying.clear()
	b.powers.use(_power(b, &"volley"), [])
	b.tick(1.0 / 30.0)
	var by := b.shots._flying.map(func(v: Shots.Volley) -> StringName: return v.by.id)
	t.check(&"ballista_battery" in by and &"trebuchet_battery" in by, "only %s shoot" % [by])
	t.check(b.regiments[5]._reload <= 0.0 and b.regiments[0]._reload == 50.0, "archers must be ready, too, and shoot once they are in range")
