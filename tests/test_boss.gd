extends RefCounted

func _part(b: Battle, id: String) -> BossPart:
	return b.boss.part(StringName(id))


func test_the_chest_covers_the_core(t) -> void:
	var b: Battle = t.battle()
	b.begin()
	var core := _part(b, "CORE")
	var chest := _part(b, "CHEST")
	core.hurt(1e6, 1.0)
	t.check(core.share() == 1.0 and not core.is_open(), "the core was hurt through the chest")
	(b.get_node("Commander") as Commander).order_attack(b.regiments, core)
	t.check(b.regiments.all(func(r: Regiment) -> bool: return r.target == chest), "an order for the core must first go to the chest")
	chest.hurt(1e6, 1.0)
	t.check(chest.is_broken() and core.is_open(), "the core is not open")
	t.check(b.boss.is_down(), "it does not go down")
	t.run(b, 0.5)
	t.check(b.regiments.all(func(r: Regiment) -> bool: return r.target == core), "the army does not go on to the core")


func test_a_part_goes_from_intact_to_cracked_to_shattered(t) -> void:
	var b: Battle = t.battle()
	b.begin()
	var arms := _part(b, "ARMS")
	var seen: Array[String] = []
	arms.cracked.connect(func() -> void: seen.append("cracked"))
	arms.broke.connect(func() -> void: seen.append("broke"))
	var whole := arms.harm(100.0, 0.0)
	arms.hurt(arms.def.hp * 1.2, 0.0) # half of it is swallowed by armour
	t.check(arms.condition == BossPart.Condition.CRACKED, "it should be cracked at %.2f" % arms.share())
	t.check(arms.harm(100.0, 0.0) > whole, "cracked armour must protect less")
	arms.hurt(1e6, 1.0)
	arms.hurt(1e6, 1.0)
	t.check(seen == (["cracked", "broke"] as Array[String]), "events: %s" % [seen])
	t.check(arms.blocks.all(func(s: StoneBlock) -> bool: return s.visible == s.core_piece), "its armour is still on")


func test_breaking_the_core_kills_it_and_the_signs_say_so(t) -> void:
	var b: Battle = t.battle()
	b.begin()
	_part(b, "CHEST").hurt(1e6, 1.0)
	var said: Array[String] = []
	b.said.connect(func(text: String) -> void: said.append(text))
	_part(b, "CORE").hurt(1e6, 1.0)
	t.check(b.over and b.won and b.boss.state == Boss.State.DEAD, "it lives")
	t.check(said == (["The Trilith falls!"] as Array[String]), "the player reads %s" % [said])
	var hud: Hud = b.get_node("Hud")
	await t.process_frame
	await t.process_frame
	t.check(hud.condition.text == "Core broken", "the sign says %s" % hud.condition.text)
	t.run(b, 5.0)
	t.check(b.boss.state == Boss.State.DEAD, "it got up again")


func test_piercing_beats_armour(t) -> void:
	var b: Battle = t.battle()
	var chest := _part(b, "CHEST")
	t.check(chest.harm(100.0, 0.85) > 4.0 * chest.harm(100.0, 0.05), "ballistas must be the answer to the chest")


func test_a_broken_part_takes_its_attack_with_it(t) -> void:
	var b: Battle = t.battle()
	b.begin()
	_part(b, "ARMS").hurt(1e6, 1.0)
	_part(b, "LEGS").hurt(1e6, 1.0)
	(b.get_node("Commander") as Commander).order_attack(b.regiments, _part(b, "CHEST"))
	for i in 30 * 40:
		b.tick(1.0 / 30.0)
		if b.boss.state == Boss.State.WINDUP and b.boss.attack.id != &"beam":
			t.check(false, "it still uses %s" % b.boss.attack.id)
			return


func test_every_blow_is_shown_before_it_lands(t) -> void:
	var b: Battle = t.battle()
	b.begin()
	(b.get_node("Commander") as Commander).order_attack(b.regiments, _part(b, "LEGS"))
	var landed := 0
	for i in 5:
		if not t.until(b, func() -> bool: return b.boss.state == Boss.State.WINDUP): break
		var shown := b.boss.area
		t.check(not b.boss.telegraph().is_empty(), "nothing on the ground")
		var from := b.clock.now
		t.until(b, func() -> bool: return b.boss.state != Boss.State.WINDUP)
		if b.boss.state != Boss.State.STRIKE: continue
		landed += 1
		t.check(b.boss.area == shown, "it strikes another place than it showed")
		t.check(b.clock.now - from >= b.boss.attack.windup - 0.05, "only %.2f s of warning" % (b.clock.now - from))
		t.until(b, func() -> bool: return b.boss.state != Boss.State.STRIKE)
	t.check(landed >= 3, "only %d blows" % landed)


func test_only_those_on_the_marked_ground_are_hit(t) -> void:
	var b: Battle = t.battle()
	var r := b.regiments[0]
	b.begin()
	b.boss.state = Boss.State.WAIT
	var area := StrikeArea.circle(r.middle + Vector2(6, 0), 4.0)
	var inside := {}
	for i in r.soldiers.count: if area.depth(r.soldiers.at(i, b.clock.now)) > 0.0: inside[i] = true
	r.suffer(area, 60.0, 6.0, b.clock.now)
	for i in r.soldiers.count: t.check((r.soldiers.mode(i) != Soldiers.Mode.MARCH) == inside.has(i), "soldier %d" % i)
	t.check(inside.size() > 10 and r.count() == 120, "60 is not enough to kill a healthy spearman")
	t.run(b, 8.0)
	t.check(r.soldiers.landed(b.clock.now).is_empty() and r.count() == 120 and not r.is_marching(), "they do not come back into the ranks")


func test_swords_reach_the_core_only_while_it_is_down(t) -> void:
	var b: Battle = t.battle()
	b.begin()
	var core := _part(b, "CORE")
	t.check(not core.is_reachable(), "reachable while it stands")
	_part(b, "CHEST").hurt(1e6, 1.0)
	t.check(core.is_reachable(), "not reachable while it is down")
	t.until(b, func() -> bool: return not b.boss.is_down())
	t.check(not core.is_reachable(), "still reachable after it got up")


func test_the_legs_of_the_trilith_never_slide(t) -> void:
	var b: Battle = t.battle()
	b.begin()
	var rig := b.boss.rig as TrilithRig
	var steps := 0
	for i in 30 * 14:
		var feet := rig._feet.duplicate()
		var on_ground := [rig._step[0] >= 1.0, rig._step[1] >= 1.0]
		b.tick(1.0 / 30.0)
		for side in 2:
			if on_ground[side] and rig._step[side] >= 1.0: t.check(feet[side] == rig._feet[side], "a foot slid")
			if not on_ground[side] and rig._step[side] >= 1.0: steps += 1
	t.check(steps >= 3, "it made %d steps" % steps)
