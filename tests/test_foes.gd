extends RefCounted

func _meet(t, id: String) -> Battle:
	var run := RunState.begin(load("res://data/run/climb.tres"), 1)
	var way := run.routes()[0]
	way.foe = load("res://data/bosses/%s/%s.tres" % [id, id])
	var b: Battle = load("res://battle/battle.tscn").instantiate()
	b.def = run.battle_def(way)
	t.root.add_child(b)
	b.set_process(false)
	return b


func test_every_lesser_foe_can_be_beaten_by_the_first_army(t) -> void:
	for id: String in ["cairn", "dolmen", "menhir"]:
		var b := _meet(t, id)
		var seconds := Captain.new(b, Captain.Style.STEADY).play()
		t.check(b.won and seconds > 30.0, "%s: %s after %.0f s" % [id, "won" if b.won else "lost", seconds])
		b.free()


func test_every_foe_uses_all_it_can_do(t) -> void:
	var climb: RunDef = load("res://data/run/climb.tres")
	for foe in climb.foes:
		var id := String(foe.id)
		var b := _meet(t, id)
		b.begin()
		for p in b.boss.parts: p.hp = 1e9
		b.boss.phase = 3 # everything is allowed
		(b.get_node("Commander") as Commander).order_attack(b.regiments, b.boss.default_part())
		if id == "bastion": b.regiments[0].move_to(Placement.new(b.regiments[0].form, Vector2(0, -40), Vector2(0, -1), 20)) # somebody has to stand in its way
		var seen := {}
		for i in 30 * 90:
			b.tick(1.0 / 30.0)
			if b.boss.attack: seen[b.boss.attack.id] = true
			if b.over: break
		t.check(seen.size() == b.boss.def.attacks.size(), "%s only used %s" % [id, seen.keys()])
		b.free()


func test_a_charge_carries_the_foe_down_its_lane_and_breaks_on_spears(t) -> void:
	var b := _meet(t, "dolmen")
	var spears := b.regiments[0]
	(b.get_node("Commander") as Commander).order_formation([spears] as Array[Regiment], &"square")
	b.begin()
	b.boss.state = Boss.State.WAIT
	t.run(b, 3.0)
	b.boss.def = b.boss.def.duplicate()
	b.boss.def.attacks = b.boss.def.attacks.filter(func(a: BossAttackDef) -> bool: return a.charges)
	b.boss.wake()
	t.check(t.until(b, func() -> bool: return b.boss.state == Boss.State.STRIKE), "it never charges")
	var lane := b.boss.area
	var from := b.boss.flat
	t.check(from.distance_to(lane.a) < 0.5, "the lane does not begin at its feet")
	var legs := b.boss.part(&"LEGS")
	var hp := legs.hp
	t.until(b, func() -> bool: return b.boss.state != Boss.State.STRIKE)
	t.check(b.boss.is_down() or b.boss.flat.distance_to(lane.b) < 2.0, "it stops %.1f before the end" % b.boss.flat.distance_to(lane.b))
	if lane.depth(spears.placement.middle) > 0.3: t.check(legs.hp < hp, "the spears do not hurt it")
