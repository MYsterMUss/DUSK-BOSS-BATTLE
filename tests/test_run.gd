extends RefCounted

const SAVE := "user://test_climb.json"


func _def() -> RunDef:
	return load("res://data/run/climb.tres")


func _fight(t, run: RunState, way := 0) -> Battle:
	var b: Battle = load("res://battle/battle.tscn").instantiate()
	b.def = run.battle_def(run.routes()[way])
	t.root.add_child(b)
	b.set_process(false)
	return b


func _win(b: Battle) -> void:
	b.begin()
	for p in b.boss.parts: if not p.def.vital: p.hurt(1e9, 1.0)
	b.boss.part(&"CORE").hurt(1e9, 1.0)


func test_the_same_seed_gives_the_same_climb_and_another_one_does_not(t) -> void:
	var names := func(seed_: int) -> String:
		var r := RunState.begin(_def(), seed_)
		var out := ""
		for n in _def().levels():
			r.level = n
			for way in r.routes(): out += "%s %d," % [way.title(), way.field_seed]
			for reward in r.rewards(): out += reward.title() + ","
		return out
	t.check(names.call(5) == names.call(5), "seed 5 gives two different climbs")
	t.check(names.call(5) != names.call(6), "seeds 5 and 6 give the same climb")


func test_the_boss_waits_at_the_top_and_nowhere_else(t) -> void:
	for s in 30:
		var r := RunState.begin(_def(), s)
		for n in _def().levels():
			r.level = n
			var ways := r.routes()
			if n == _def().levels() - 1: t.check(ways.size() == 1 and ways[0].kind == RunState.Kind.BOSS and ways[0].foe == _def().final_boss, "the top is %s" % ways[0].title())
			else:
				t.check(ways.size() >= 2 and ways[0].foe != ways[1].foe, "level %d gives no choice" % (n + 1))
				t.check(ways.all(func(w: RunState.Route) -> bool: return w.foe != _def().final_boss), "the final boss stands on level %d" % (n + 1))
				t.check(ways.any(func(w: RunState.Route) -> bool: return w.kind == RunState.Kind.CAMP) == (n + 1 in _def().camp_levels), "camp on level %d" % (n + 1))


func test_foes_grow_and_the_files_stay_as_they_are(t) -> void:
	var r := RunState.begin(_def(), 3)
	var way := r.routes()[0]
	var before := way.foe.parts[0].hp
	var low := r.foe_of(way).parts[0].hp
	r.level = 4
	t.check(r.foe_of(way).parts[0].hp > low * 1.5, "level 5 is not harder")
	t.check(r.foe_of(way).attacks[0].damage > way.foe.attacks[0].damage, "it does not hit harder")
	t.check(way.foe.parts[0].hp == before, "the file was changed")
	way.affixes.assign(_def().affixes)
	t.check(r.foe_of(way).attacks[0].cooldown < way.foe.attacks[0].cooldown and r.foe_of(way).terror > way.foe.terror, "affixes do nothing")


func test_boons_change_the_right_regiments_only(t) -> void:
	var r := RunState.begin(_def(), 1)
	var swords := r.troops[1]
	var spears := r.troops[0]
	var file := swords.def.melee_attack
	for id in ["keen_swords", "deep_roots"]: r.boons.append(load("res://data/run/boons/%s.tres" % id))
	t.check(is_equal_approx(r.fighter(swords).melee_attack, file * 1.3), "swords hit with %.1f" % r.fighter(swords).melee_attack)
	t.check(is_equal_approx(r.fighter(spears).melee_attack, spears.def.melee_attack), "spears got the boon of the swords")
	t.check(swords.def.melee_attack == file, "the file was changed")
	var rules := r.battle_def(r.routes()[0]).rules
	t.check(rules.brace_reflect > _def().rules.brace_reflect, "the rules did not change")
	swords.experience = 4
	t.check(r.fighter(swords).melee_attack > file * 1.5 and r.fighter(swords).base_leadership <= 100.0, "veterans are not better")


func test_a_full_army_finds_room_on_the_field(t) -> void:
	var r := RunState.begin(_def(), 1)
	while r.troops.size() < _def().most_regiments: r._join(_def().recruits[r.troops.size() % _def().recruits.size()])
	var b := _fight(t, r)
	for i in b.regiments.size():
		var a := b.regiments[i]
		t.check(a.def.id == r.troops[i].def.id, "regiment %d is somebody else" % i)
		var box := Rect2(a.soldiers.at(0, 0.0), Vector2.ZERO)
		for k in a.soldiers.count:
			var p := a.soldiers.at(k, 0.0)
			box = box.expand(p)
			t.check(p.y > b.def.deploy_from and maxf(absf(p.x), absf(p.y)) < Battlefield.PLAY, "%s stands at %s" % [a.def.id, p])
		for j in i:
			var other := b.regiments[j]
			for k in other.soldiers.count: if box.has_point(other.soldiers.at(k, 0.0)): return t.check(false, "%s stands in %s" % [other.def.id, a.def.id])


func test_the_dead_stay_dead_and_those_who_ran_come_back(t) -> void:
	var r := RunState.begin(_def(), 2)
	r.def = r.def.duplicate()
	r.def.heal = 0.0
	var way := r.routes()[0]
	var b := _fight(t, r)
	b.begin()
	b.boss.state = Boss.State.WAIT
	for k in 50: b.regiments[0].soldiers.hp[b.regiments[0].soldiers.ranks[k]] = 0.0
	for i in b.regiments[1].soldiers.count: b.regiments[1].soldiers.hp[i] = 0.0
	b.regiments[2].spirit.leadership = 0.0
	b.regiments[2].spirit.rules = b.regiments[2].spirit.rules.duplicate()
	b.regiments[2].spirit.rules.recover_running = 0.0
	b.regiments[2].spirit.rules.aura_rally = 0.0
	t.until(b, func() -> bool: return not b.regiments[2].is_alive(), 60.0)
	t.check(b.regiments[2].ran_off == 100, "%d archers ran off" % b.regiments[2].ran_off)
	b.boss.state = Boss.State.ADVANCE
	_win(b)
	r.after_battle(b, way)
	var ids := r.troops.map(func(x: RunState.Troop) -> StringName: return x.def.id)
	t.check(ids == ([&"spear_guard", &"skirmishers", &"ballista_battery", &"standard_bearers"] as Array), "the army is %s" % [ids])
	t.check(r.troops[0].men == 70 and r.troops[1].men == 100, "%d spears, %d archers" % [r.troops[0].men, r.troops[1].men])
	t.check(r.fallen == 170, "%d counted as fallen" % r.fallen)
	t.check(r.stage == RunState.Stage.REWARD and r.troops[0].experience == 1, "no reward or no experience")


func test_healing_never_goes_beyond_full_strength(t) -> void:
	var r := RunState.begin(_def(), 2)
	r.troops[0].men = 20
	r.camp()
	t.check(r.level == 1 and r.troops[0].men == 100, "the camp heals to %d" % r.troops[0].men)
	for i in 9: r._heal(1.0)
	t.check(r.troops.all(func(x: RunState.Troop) -> bool: return x.men == r.full(x)), "too many men")


func test_a_worn_army_is_offered_reinforcements_and_a_full_one_no_recruits(t) -> void:
	var r := RunState.begin(_def(), 4)
	var is_refill := func(x: RunState.Reward) -> bool: return x.boon == null and x.recruit == null
	t.check(r.rewards().size() == 3 and not r.rewards().any(is_refill), "a fresh army needs no reinforcements")
	for x in r.troops: x.men = maxi(1, x.men / 3)
	t.check(r.rewards().any(is_refill), "a worn army gets no reinforcements")
	while r.troops.size() < _def().most_regiments: r._join(_def().recruits[0])
	t.check(r.rewards().all(func(x: RunState.Reward) -> bool: return x.recruit == null), "an eleventh regiment")
	for b in _def().boons: for n in b.most: r.boons.append(b)
	t.check(r.rewards().all(func(x: RunState.Reward) -> bool: return x.boon == null), "a boon beyond its limit")


func test_a_saved_run_goes_on_where_it_was(t) -> void:
	var r := RunState.begin(_def(), 77)
	r.level = 3
	r.troops[2].men = 41
	r.troops[2].experience = 3
	r.boons.append(_def().boons[2])
	var back := RunState.from_dict(_def(), JSON.parse_string(JSON.stringify(r.to_dict())))
	t.check(back != null and back.to_dict() == r.to_dict(), "it comes back as %s" % [back.to_dict() if back else {}])
	t.check(back.routes()[1].title() == r.routes()[1].title(), "the ways up changed")
	for broken: Dictionary in [{}, { level = 99, boons = [], troops = [] }, { level = 1, boons = ["nonsense"], troops = [] }, { level = 1, boons = [], troops = [{ id = "nobody" }] }, { level = 1, boons = [], troops = [] }]:
		t.check(RunState.from_dict(_def(), broken) == null, "a broken save is taken: %s" % broken)


func _screen(t) -> Run:
	var run: Run = load("res://run/run.tscn").instantiate()
	run.save_path = SAVE
	t.root.add_child(run)
	return run


func test_the_screens_lead_from_the_title_to_the_second_level(t) -> void:
	DirAccess.remove_absolute(SAVE)
	var run := _screen(t)
	await t.process_frame
	t.check(run.choices.get_child_count() == 3 and run._saved == null, "without a save the title offers %d things" % run.choices.get_child_count())
	run.start(9)
	t.check(run.choices.get_child_count() == 2, "%d ways" % run.choices.get_child_count())
	(run.choices.get_child(0) as Button).pressed.emit()
	t.check(run.battle != null and not run.screen.visible, "no battle")
	run.battle.set_process(false)
	_win(run.battle)
	t.check(run.state.stage == RunState.Stage.REWARD, "no reward after a victory")
	var hud: Hud = run.battle.get_node("Hud")
	(hud.get_node("%Again") as Button).pressed.emit()
	for i in 4: await t.process_frame
	t.check(run.battle == null and run.screen.visible and Engine.time_scale == 1.0, "the battle does not end")
	t.check(run.choices.get_child_count() == 3, "%d rewards" % run.choices.get_child_count())
	var before := run.state.troops.size() + run.state.boons.size()
	(run.choices.get_child(0) as Button).pressed.emit()
	t.check(run.state.level == 1 and run.state.troops.size() + run.state.boons.size() == before + 1, "the reward or the next level is missing")
	run.free()
	var again := _screen(t)
	await t.process_frame
	t.check(again._saved != null and again._saved.level == 1 and again.choices.get_child_count() == 4, "it was not saved")
	again.free()
	DirAccess.remove_absolute(SAVE)


func test_a_defeat_ends_the_run_and_its_save(t) -> void:
	var run := _screen(t)
	await t.process_frame
	run.start(9)
	run.fight(run.state.routes()[0])
	run.battle.set_process(false)
	run.battle.begin()
	for r in run.battle.regiments: r.spirit.leadership = 0.0
	run.battle.tick(1.0 / 30.0)
	t.check(run.state.stage == RunState.Stage.LOST and run._saved == null, "the run goes on")
	var file: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	t.check(file.run == null and file.best == 1.0, "the file still holds %s" % file)
	run.free()
	DirAccess.remove_absolute(SAVE)


func test_felling_the_giant_wins_the_run(t) -> void:
	var r := RunState.begin(_def(), 8)
	r.level = _def().levels() - 1
	var b := _fight(t, r)
	_win(b)
	r.after_battle(b, r.routes()[0])
	t.check(r.stage == RunState.Stage.WON and r.has_ended(), "it goes on after the top")


func test_a_click_on_a_sign_of_the_mountain_chooses_that_way(t) -> void:
	var run := _screen(t)
	await t.process_frame
	run.start(12)
	var way := run.way_up
	t.check(way.ways.size() == run.state.routes().size(), "%d signs for %d ways" % [way.ways.size(), run.state.routes().size()])
	for k in way.ways.size(): t.check(way._way_under(way.to_screen(way._sign_at(k))) == k, "sign %d cannot be hit" % k)
	t.check(way._way_under(Vector2(4, 4)) == -1, "the sky is a sign")
	var foe := run.state.routes()[1].foe.id
	way.chosen.emit(1)
	t.check(run.battle != null and run.battle.def.boss.id == foe, "the click leads to another foe")
	t.check(run.choices.get_child_count() == 0, "the portraits are still drawn behind the battle")
	run.free()
	DirAccess.remove_absolute(SAVE)


func test_every_level_has_its_place_on_the_mountain(t) -> void:
	var levels := _def().levels()
	for n in levels:
		var at := Painting.stop(n, levels)
		t.check(Rect2(20, 30, 230, 185).has_point(at), "level %d is at %s" % [n + 1, at])
		if n > 0: t.check(at.y < Painting.stop(n - 1, levels).y, "level %d is not higher than the one before" % (n + 1))
		if n < levels - 1:
			var way := Painting.trail(n, levels)
			t.check(way[0].distance_to(at) < 3.0 and way[way.size() - 1].distance_to(Painting.stop(n + 1, levels)) < 6.0, "the trail from level %d ends elsewhere" % (n + 1))
	for f in _def().foes + ([_def().final_boss] as Array[BossDef]): t.check(Glyphs.ROWS.has(f.id), "no sign for %s" % f.id)


func test_the_single_battle_leads_back_to_the_title(t) -> void:
	var run := _screen(t)
	await t.process_frame
	run.fight_alone()
	run.battle.set_process(false)
	t.check(run.battle.def == run.single and run.state == null, "it is part of a climb")
	_win(run.battle)
	run.battle.left.emit()
	for i in 4: await t.process_frame
	t.check(run.battle == null and run.screen.visible and run.title.text == "DUSK", "it does not lead back")
	run.free()
	DirAccess.remove_absolute(SAVE)
