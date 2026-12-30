extends RefCounted

func _fight(t) -> Battle:
	var b: Battle = t.battle()
	b.begin()
	b.boss.state = Boss.State.WAIT
	return b


func _by_role(b: Battle, role: RegimentDef.Role) -> Regiment:
	for r in b.regiments: if r.def.role == role: return r
	return null


func test_a_flat_shot_needs_a_free_line_near_the_machine(t) -> void:
	var b := _fight(t)
	var machines := _by_role(b, RegimentDef.Role.DIRECT_ARTILLERY)
	var chest := b.boss.part(&"CHEST")
	var start := b.field.on_ground(machines.middle, Regiment.MUZZLE)
	var line := b.line_of_fire(start, chest.heart(0), 1.6)
	var way := machines.middle.distance_to(b.boss.flat)
	t.check(line != null and line.a.distance_to(line.b) < way * 0.25, "a bolt at the chest must soon be over their heads")
	var low := b.line_of_fire(start, b.field.on_ground(b.boss.flat, 1.0), 1.6)
	t.check(low.a.distance_to(low.b) > way * 0.95, "a bolt at the ground hits everybody on its way")
	var friends := b.regiments[1]
	friends.move_to(Placement.new(friends.form, machines.middle + Vector2(0, -4), Vector2(0, -1), 40))
	(b.get_node("Commander") as Commander).order_attack([machines] as Array[Regiment], chest)
	t.run(b, 20.0)
	t.check(machines.is_blocked, "they shoot through their own men")
	var hp := chest.hp
	for r in b.regiments: if r != machines: r._reload = 1e6
	b.boss.state = Boss.State.ADVANCE
	b.boss.def = b.boss.def.duplicate()
	b.boss.def.walk_speed = 0.0
	b.boss.def.attacks = [] as Array[BossAttackDef]
	t.run(b, 4.0)
	t.check(chest.hp == hp, "the chest was hit through a shut line")
	friends.move_to(Placement.new(friends.form, machines.middle + Vector2(20, -4), Vector2(0, -1), 40))
	t.run(b, 9.0)
	var shut := 0
	for i in machines.soldiers.ranks: if b.is_line_shut(b.field.on_ground(machines.soldiers.at(i, b.clock.now), Regiment.MUZZLE), chest.heart(0), machines): shut += 1
	t.check(shut > 0 and shut < 6 and not machines.is_blocked, "each machine must look for itself: %d are shut" % shut)
	hp = chest.hp
	friends.move_to(Placement.new(friends.form, machines.middle + Vector2(55, -4), Vector2(0, -1), 20))
	t.run(b, 14.0)
	t.check(not machines.is_blocked and chest.hp < hp, "the line is free, but nobody shoots")


func test_a_high_shot_flies_over_friends_but_not_at_a_near_target(t) -> void:
	var b := _fight(t)
	var machines := _by_role(b, RegimentDef.Role.ARC_ARTILLERY)
	t.check(machines.def.arc_type == RegimentDef.Arc.HIGH_ARC and machines.def.min_range > 0.0, "it is no trebuchet")
	var way := (b.boss.flat - machines.middle).normalized()
	b.regiments[1].move_to(Placement.new(b.regiments[1].form, machines.middle + way * 5.0, way, 40))
	t.run(b, 10.0)
	machines._reload = 0.0
	var flying := b.shots._flying.size()
	b.tick(1.0 / 30.0)
	t.check(b.shots._flying.size() == flying + 1 and not machines.is_blocked, "friends in front stop it")
	machines.move_to(Placement.new(machines.form, b.boss.flat + Vector2(0, 20), Vector2(0, -1), 3))
	t.until(b, func() -> bool: return not machines.is_marching(), 90.0)
	t.check(not machines.is_marching(), "it never arrives")
	machines._reload = 0.0
	var before := b.shots._flying.filter(func(v: Shots.Volley) -> bool: return v.by == machines.def).size()
	b.tick(1.0 / 30.0)
	t.check(b.shots._flying.filter(func(v: Shots.Volley) -> bool: return v.by == machines.def).size() <= before, "it hits what stands under its arm")
	machines.attack(b.boss.part(&"LEGS"))
	t.until(b, func() -> bool: return not machines.is_marching(), 90.0)
	t.check(machines.middle.distance_to(b.boss.flat) > machines.def.min_range - 2.0, "it does not step back to its shortest range")


func test_missiles_hurt_friends_where_they_come_down(t) -> void:
	var b := _fight(t)
	var stones := _by_role(b, RegimentDef.Role.ARC_ARTILLERY).def
	var r := b.regiments[1]
	var at := r.middle
	b.friendly_fire(StrikeArea.circle(at, stones.friendly_fire_radius), stones)
	t.check(b.killed_by_friends > 5 and b.killed_by_friends < 60, "a stone killed %d" % b.killed_by_friends)
	t.check(b.regiments[0].count() == 120 and b.regiments[2].count() == 120, "it hurt men who stood elsewhere")
	var legs := b.boss.part(&"LEGS")
	var strays := 0
	var archers := _by_role(b, RegimentDef.Role.SKIRMISHER)
	for i in 20:
		b.shots._flying.clear()
		var from := PackedVector3Array()
		for k in 100: from.append(b.field.on_ground(archers.middle, 1.6))
		b.shots.volley(from, legs, 0, archers, b.clock.now)
		var v := b.shots._flying[0]
		strays += v.danger.size()
		t.check(is_equal_approx(v.power, (100 - v.danger.size()) * archers.def.missile_damage), "strays count as hits")
	t.check(absf(strays / 2000.0 - archers.def.scatter) < 0.03, "%.2f of the arrows go astray" % (strays / 2000.0))
