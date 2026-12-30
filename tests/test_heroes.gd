extends RefCounted

const SAVE := "user://test_heroes.json"


func _def() -> RunDef:
	return load("res://data/run/climb.tres")


## A battle of the climb with this hero. The boss does nothing until the test wants it to.
func _fight(t, hero: StringName, foe := "dolmen", more: Array[String] = []) -> Battle:
	var run := RunState.begin(_def(), 1, _def().hero(hero))
	for r in more: run._join(load("res://data/regiments/%s.tres" % r))
	var way := run.routes()[0]
	way.foe = load("res://data/bosses/%s/%s.tres" % [foe, foe])
	var b: Battle = load("res://battle/battle.tscn").instantiate()
	b.def = run.battle_def(way)
	t.root.add_child(b)
	b.set_process(false)
	b.begin()
	b.boss.state = Boss.State.WAIT
	b.powers.resolve = 100.0
	return b


func _guard(b: Battle) -> Regiment:
	for r in b.regiments: if r.def.aura_radius > 0.0: return r
	return null


func _power(b: Battle, id: StringName) -> PowerDef:
	for p in b.powers.known: if p.id == id: return p
	return null


## Puts a regiment somewhere at once.
func _put(r: Regiment, at: Vector2) -> void:
	r.placement = Placement.new(r.form, at, (r.battle.boss.flat - at).normalized(), r.form.default_files(r.count()))
	var places := r._places()
	for k in places.size(): r.soldiers.stand(r.soldiers.ranks[k], places[k], r.placement.forward)
	r._arrive = 0.0
	r._look_around()


func test_six_complete_heroes_with_nothing_in_common(t) -> void:
	var heroes := _def().heroes
	t.check(heroes.size() == 6, "%d heroes" % heroes.size())
	var seen := {}
	for h in heroes:
		t.check(h.problems().is_empty(), "%s: %s" % [h.id, ", ".join(h.problems())])
		for thing: Variant in [h.id, h.faction, h.picture, h.colour, h.guard, h.gift] + h.powers + h.boons:
			t.check(not seen.has(thing), "%s shares %s with somebody" % [h.id, thing])
			seen[thing] = true
		for p in h.powers + ([] as Array[PowerDef]): t.check(p.text != "", "%s says nothing" % p.id)
	for b in _def().all_boons(): t.check(b.problems().is_empty(), "%s: %s" % [b.id, ", ".join(b.problems())])


func test_the_pictures_of_the_heroes_are_drawn(t) -> void:
	var small := (load("res://art/hero_sprites.png") as Texture2D).get_image()
	var large := (load("res://art/hero_portraits.png") as Texture2D).get_size()
	t.check(large == Vector2(96 * _def().heroes.size(), 112), "the portraits are %s" % large)
	for h in _def().heroes:
		for n in 18:
			var pixels := 0
			for y in 32: for x in 32: if small.get_pixel(n * 32 + x, h.guard.leader_picture * 32 + y).a > 0.5: pixels += 1
			t.check(pixels > 120, "%s, picture %d is almost empty" % [h.id, n])
		t.check(Rect2(0, 0, 96, 112).encloses(h.face), "the face of %s is outside its picture" % h.id)


func test_a_hero_stands_in_front_of_the_guard(t) -> void:
	for h in _def().heroes:
		var b := _fight(t, h.id)
		var g := _guard(b)
		t.check(g.def.id == h.guard.id and is_equal_approx(g.soldiers.hp[0], g.def.leader_health) and g.has_leader(), "%s does not lead" % h.id)
		var ahead := INF
		for i in range(1, g.soldiers.count): ahead = minf(ahead, (g.soldiers.at(0, 0.0) - g.soldiers.at(i, 0.0)).dot(g.placement.forward))
		t.check(ahead > 1.5, "%s stands %.1f ahead" % [h.id, ahead])
		t.check(b.powers.known == h.powers and b.powers.bearer() == g, "%s has the wrong commands" % h.id)
		g.move_to(Placement.new(g.form, g.middle + Vector2(20, 6), Vector2(0, -1), 6))
		t.run(b, 8.0)
		t.check((g.soldiers.at(0, b.clock.now) - g.middle).dot(g.placement.forward) > 1.5, "%s is lost on the march" % h.id)
		b.free()


func test_when_the_hero_falls_there_are_no_more_commands(t) -> void:
	var b := _fight(t, &"brannoc")
	var g := _guard(b)
	var fell := [0]
	g.leader_fell.connect(func() -> void: fell[0] += 1)
	var others := b.regiments[0].spirit.leadership
	var at := g.soldiers.at(0, b.clock.now)
	g.suffer(StrikeArea.circle(at, 1.0), 1e6, 2.0, b.clock.now)
	g.suffer(StrikeArea.circle(at, 1.0), 1.0, 2.0, b.clock.now)
	t.check(fell[0] == 1 and g.is_alive() and not g.has_leader(), "fell %d times" % fell[0])
	t.check(b.powers.bearer() == null and not b.powers.use(_power(b, &"stone_skin"), []), "somebody still gives commands")
	t.check(b.regiments[0].spirit.leadership < others - 10.0, "nobody cares")
	t.run(b, 3.0)
	b.powers.use(_power(b, &"repair"), [])
	t.check(g.soldiers.hp[0] <= 0.0, "the hero got up again")


func test_chains_hold_a_giant_and_pull_a_flyer_down(t) -> void:
	var b := _fight(t, &"brannoc", "orrery")
	var chains := _power(b, &"chains")
	b.boss.def.attacks = [] as Array[BossAttackDef]
	b.boss.state = Boss.State.ADVANCE
	_put(_guard(b), b.boss.flat + Vector2(0, chains.distance + 10.0))
	t.check(not b.powers.use(chains, []), "they reach across the whole field")
	_put(_guard(b), b.boss.flat + Vector2(0, 26))
	t.check(not b.boss.is_low(), "it is low already")
	t.check(b.powers.use(chains, []), "they cannot be used")
	var from := b.boss.flat
	t.run(b, 2.0)
	t.check(b.boss.is_held() and b.boss.is_low() and b.boss.part(&"WINGS").is_reachable(), "it still flies")
	t.check(b.boss.flat.distance_to(from) < 2.0, "it moved %.1f in chains" % b.boss.flat.distance_to(from))
	t.run(b, chains.seconds)
	t.check(not b.boss.is_held() and not b.boss.is_low(), "the chains never break")
	t.check(b.effects._spells.is_empty(), "the chains are still drawn")


func test_a_blind_giant_strikes_at_nothing(t) -> void:
	var b := _fight(t, &"maelis")
	_put(_guard(b), b.boss.flat + Vector2(0, 20))
	_put(b.regiments[0], b.boss.flat + Vector2(8, 6))
	b.boss.state = Boss.State.ADVANCE
	t.check(b.powers.use(_power(b, &"mist"), []), "it cannot be used")
	t.run(b, 6.0)
	t.check(b.boss.state == Boss.State.ADVANCE and b.boss.is_blind(), "it is in %s" % Boss.State.keys()[b.boss.state])
	t.check(t.until(b, func() -> bool: return b.boss.state == Boss.State.WINDUP, 20.0), "it never sees again")


func test_the_slowed_giant_needs_twice_as_long(t) -> void:
	var times: Array[float] = []
	for slow: bool in [false, true]:
		var b := _fight(t, &"caelum")
		_put(_guard(b), b.boss.flat + Vector2(0, 24))
		b.boss.stagger()
		if slow: t.check(b.powers.use(_power(b, &"slow_hour"), []), "it cannot be used")
		b.boss.def.stagger_seconds = 2.5
		var from := b.clock.now
		t.until(b, func() -> bool: return not b.boss.is_down(), 30.0)
		times.append(b.clock.now - from)
		b.free()
	t.check(absf(times[1] / times[0] - 2.0) < 0.1, "%.1f s and %.1f s" % [times[0], times[1]])


func test_a_star_strikes_the_part_that_is_attacked_and_weakness_counts(t) -> void:
	var b := _fight(t, &"caelum")
	_put(_guard(b), b.boss.flat + Vector2(0, 30))
	b.boss.def.attacks = [] as Array[BossAttackDef]
	b.boss.state = Boss.State.ADVANCE
	for r in b.regiments: r._reload = 1e6
	var legs := b.boss.part(&"LEGS")
	var star := _power(b, &"falling_star")
	b.regiments[0].target = legs
	b.regiments[0].order = Regiment.Order.HOLD
	var loss := func() -> float:
		b.powers.resolve = 100.0
		var before := legs.hp
		b.powers.use(star, [b.regiments[0]] as Array[Regiment])
		b.tick(1.0 / 30.0)
		t.check(legs.hp == before, "it strikes before it lands")
		t.run(b, 1.2)
		return before - legs.hp
	var plain: float = loss.call()
	t.check(plain > star.strikes * 0.8 and b.boss.default_part().share() == 1.0, "the legs lose %.0f" % plain)
	b.powers.resolve = 100.0
	var weak := _power(b, &"weakness")
	b.powers.use(weak, [])
	t.check(absf(loss.call() / plain - weak.exposes) < 0.02, "the weakness does not count")


func test_the_fallen_get_up_but_never_more_than_there_were(t) -> void:
	var b := _fight(t, &"maelis")
	var g := _guard(b)
	var r := b.regiments[0]
	_put(r, g.middle + Vector2(0, -12))
	for k in range(20, 80): r.soldiers.hp[k] = -1.0
	for k in range(20, 80): r.soldiers.throw(k, r.soldiers.at(k, b.clock.now), b.clock.now, 0.1, 0.0)
	r._gaps = true
	t.run(b, 2.0)
	t.check(r.count() == 40, "%d stand" % r.count())
	var regrowth := _power(b, &"regrowth")
	b.powers.use(regrowth, [])
	t.check(r.count() == 40 + ceili(60 * regrowth.revives), "%d stand after it" % r.count())
	var twice := {}
	for i in r.soldiers.ranks: twice[i] = true
	t.check(twice.size() == r.count(), "somebody stands twice")
	for n in 12:
		b.powers.resolve = 100.0
		b.powers.use(regrowth, [])
	t.run(b, 6.0)
	t.check(r.count() == 100 and r.survivors() == 100 and not r.is_marching(), "%d of 100" % r.count())


func test_riding_is_faster_for_its_time_only(t) -> void:
	var ways: Array[float] = []
	for fast: bool in [false, true]:
		var b := _fight(t, &"sarnai")
		var r := b.regiments[2]
		_put(r, Vector2(-60, 60))
		r.move_to(Placement.new(r.form, Vector2(70, 60), Vector2(0, -1), 20))
		var ride := _power(b, &"ride")
		if fast: b.powers.use(ride, [])
		var from := r.middle
		t.run(b, 6.0)
		ways.append(r.middle.distance_to(from))
		t.run(b, ride.seconds - 5.5)
		from = r.middle
		t.run(b, 3.0)
		ways.append(r.middle.distance_to(from))
		b.free()
	t.check(absf(ways[2] / ways[0] - 1.5) < 0.08, "%.1f and %.1f" % [ways[0], ways[2]])
	t.check(absf(ways[3] / ways[1] - 1.0) < 0.12, "afterwards %.1f and %.1f" % [ways[1], ways[3]])


func test_bows_shoot_from_the_saddle(t) -> void:
	var b := _fight(t, &"sarnai", "dolmen", ["skirmishers"])
	for id: StringName in [&"bow_riders", &"skirmishers"]:
		var r: Regiment = b.regiments.filter(func(x: Regiment) -> bool: return x.def.id == id)[0]
		_put(r, b.boss.flat + Vector2(-30, 24))
		r.move_to(Placement.new(r.form, b.boss.flat + Vector2(30, 24), Vector2(0, -1), 10))
		r._reload = 0.0
		b.shots._flying.clear()
		b.tick(1.0 / 30.0)
		t.check(b.shots._flying.any(func(v: Shots.Volley) -> bool: return v.by and v.by.id == id) == (id == &"bow_riders"), "%s on the march: %d volleys" % [id, b.shots._flying.size()])


func test_thorns_give_blows_back_without_a_brace_and_commands_add_up(t) -> void:
	var b := _fight(t, &"maelis")
	var stomp: BossAttackDef = load("res://data/bosses/dolmen/attack_stomp.tres")
	var r := b.regiments[1]
	_put(r, _guard(b).middle + Vector2(0, -14))
	b.boss.state = Boss.State.ADVANCE
	var legs := b.boss.part(&"LEGS")
	r.suffer(StrikeArea.circle(r.middle, 9.0), 5.0, 4.0, b.clock.now, stomp, legs)
	t.check(legs.share() == 1.0, "swordsmen in a line give blows back")
	b.boss.def.attacks = [] as Array[BossAttackDef]
	t.run(b, 4.0) # until they are on their feet again
	b.powers.resolve = 100.0
	b.powers.use(_power(b, &"thorns"), [])
	r.suffer(StrikeArea.circle(r.middle, 9.0), 5.0, 4.0, b.clock.now, stomp, legs)
	t.check(legs.share() < 1.0, "the thorns do nothing")
	var one := r._inspired(&"harm")
	r.feel_power(load("res://data/powers/stone_skin.tres"))
	t.check(is_equal_approx(r._inspired(&"harm"), one * 0.42), "the second command replaces the first")


func test_a_climb_belongs_to_its_hero(t) -> void:
	for h in _def().heroes:
		var run := RunState.begin(_def(), 21, h)
		t.check(run.troops.size() == h.start.size() + 1 and run.troops[-1].def == h.guard and run.boons == ([h.gift] as Array[BoonDef]), "%s starts with the wrong army" % h.id)
		var others: Array[BoonDef] = []
		for o in _def().heroes: if o != h: others.append_array(o.boons + ([o.gift] as Array[BoonDef]))
		var own := false
		for s in 120:
			run.seed_ = s
			for r in run.rewards():
				t.check(r.recruit == null or r.recruit in h.recruits, "%s is offered %s" % [h.id, r.title()])
				t.check(r.boon == null or not r.boon in others and r.boon != h.gift, "%s is offered %s" % [h.id, r.title()])
				if r.boon in h.boons: own = true
		t.check(own, "%s never sees a boon of its own" % h.id)
		run.troops[0].men = 7
		var back := RunState.from_dict(_def(), JSON.parse_string(JSON.stringify(run.to_dict())))
		t.check(back != null and back.hero == h and back.to_dict() == run.to_dict(), "%s is not saved" % h.id)


func test_a_hero_comes_back_after_the_guard_is_wiped_out(t) -> void:
	var h := _def().hero(&"sarnai")
	var run := RunState.begin(_def(), 3, h)
	run.def = run.def.duplicate()
	run.def.heal = 0.0
	var way := run.routes()[0]
	var b: Battle = load("res://battle/battle.tscn").instantiate()
	b.def = run.battle_def(way)
	t.root.add_child(b)
	b.set_process(false)
	b.begin()
	var g := _guard(b)
	for i in g.soldiers.count: g.soldiers.hp[i] = 0.0
	for p in b.boss.parts: if not p.def.vital: p.hurt(1e9, 1.0)
	b.boss.part(&"CORE").hurt(1e9, 1.0)
	run.after_battle(b, way)
	var left := run.troops.filter(func(x: RunState.Troop) -> bool: return x.def == h.guard)
	t.check(left.size() == 1 and left[0].men == ceili(h.guard.unit_count * run.def.hero_returns), "the hero is gone for good")


func test_the_player_chooses_a_hero_with_a_click_or_a_key(t) -> void:
	DirAccess.remove_absolute(SAVE)
	var run: Run = load("res://run/run.tscn").instantiate()
	run.save_path = SAVE
	t.root.add_child(run)
	await t.process_frame
	var key := func(code: Key) -> void:
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.keycode = code
		e.pressed = true
		t.root.push_input(e, true)
	(run.choices.get_child(0) as Button).pressed.emit()
	t.check(run.heroes.visible and run.heroes.get_child_count() == _def().heroes.size() and run.choices.get_child_count() == 0, "%d heroes to choose from" % run.heroes.get_child_count())
	await t.process_frame
	for card: Button in run.heroes.get_children():
		t.check(card.position.x >= 0 and card.position.x + card.size.x <= run.heroes.get_parent().size.x, "hero outside the frame")
		var lines := card.get_child(0) as VBoxContainer
		t.check(lines.get_combined_minimum_size().y <= card.size.y - 12, "hero details are clipped")
	key.call(KEY_ESCAPE)
	t.check(not run.heroes.visible and run.choices.get_child_count() == 3, "Escape does not lead back")
	key.call(KEY_1)
	key.call(KEY_3)
	t.check(run.state != null and run.state.hero.id == &"maelis" and not run.heroes.visible, "3 does not choose Maelis")
	t.check((run.get_node("%LeaderName") as Label).text == "Maelis" and (run.get_node("%Leader") as Control).visible, "nobody says who leads")
	run.show_title()
	run.show_heroes(run.fight_alone)
	key.call(KEY_6)
	t.check(run.battle != null and run.battle.def.hero.id == &"vesk", "6 does not choose Vesk")
	run.free()
	run = load("res://run/run.tscn").instantiate()
	run.save_path = SAVE
	t.root.add_child(run)
	run.show_heroes(run.fight_alone)
	(run.heroes.get_child(0) as Button).pressed.emit()
	t.check(run.battle != null and run.battle.def.hero.id == &"brannoc" and _guard(run.battle).def.id == &"guard_brannoc", "the single battle has another leader")
	t.check(run.battle.regiments.size() == run.single.army.size() and run.single.hero == null, "the army or the file changed")
	var hud: Hud = run.battle.get_node("Hud")
	await t.process_frame
	t.check((hud.get_node("%Hero") as Control).visible and (hud.get_node("%HeroName") as Label).text == "Brannoc", "the hero is not on the screen")
	run.free()
	DirAccess.remove_absolute(SAVE)


func test_iora_shields_nearby_troops_and_blesses_the_whole_army(t) -> void:
	var b := _fight(t, &"iora")
	var shield := _power(b, &"aegis")
	var far := b.regiments[0]
	var guard := _guard(b)
	_put(far, guard.middle - Vector2(0, shield.wide * guard.def.aura_radius + 5.0))
	t.check(b.powers.use(shield, []), "Iora cannot raise her shield")
	t.check(guard._inspired(&"harm") == shield.harm and not far.is_inspired(), "the shield has the wrong reach")
	var blessing := _power(b, &"consecrate")
	t.check(b.powers.use(blessing, []) and far._strength() == blessing.strength, "the blessing misses distant troops")
	t.run(b, blessing.seconds + shield.seconds)
	t.check(not guard.is_inspired() and not far.is_inspired(), "the blessing or shield never ended")
	b.free()


func test_vesk_binds_a_giant_and_reloads_shooters(t) -> void:
	var b := _fight(t, &"vesk", "maw")
	b.boss.state = Boss.State.ADVANCE
	_put(_guard(b), b.boss.flat + Vector2(0, 30))
	var snare := _power(b, &"root_snare")
	t.check(b.powers.use(snare, []) and b.boss.is_held() and b.boss.exposure() == snare.exposes, "roots do not bind and expose")
	for r in b.regiments: r._reload = 12.0
	t.check(b.powers.use(_power(b, &"thorn_rain"), []), "Vesk cannot order a volley")
	for r in b.regiments:
		t.check((r._reload == 0.0) == r.def.is_ranged(), "wrong reload for %s" % r.def.id)
	t.run(b, snare.seconds + 0.1)
	t.check(not b.boss.is_held() and b.boss.exposure() == 1.0, "the snare never ended")
	b.free()
