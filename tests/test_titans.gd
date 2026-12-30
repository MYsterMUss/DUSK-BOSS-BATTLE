extends RefCounted


func _battle(t, front: int) -> Battle:
	var b := Hunt.new().intercept(front)
	t.root.add_child(b)
	b.set_process(false)
	b.begin()
	return b


func test_titan_blueprints_and_live_phase_labels(t) -> void:
	for front in [0, 2]:
		var b := _battle(t, front)
		var boss := b.boss
		t.check(boss.def.problems().is_empty(), str(boss.def.problems()))
		t.check(boss.def.phase_names.size() == 3, "three distinct phases")
		for p in boss.parts:
			t.check(not p.blocks.is_empty() and p.heart(0).is_finite(), p.def.title)
		var hud: Hud = b.get_node("Hud")
		hud.blueprint.show()
		await t.process_frame
		await t.process_frame
		t.check(hud.blueprint.get_child_count() == boss.parts.size() + 2, "one row per part")
		t.check(hud.condition.text == boss.phase_label(), "phase label hidden")
		b.free()


func test_two_anchors_gate_six_seconds_on_the_ground(t) -> void:
	var b := _battle(t, 2)
	var boss := b.boss
	var core := boss.part(&"CORE")
	var floor_y := b.field.height(boss.flat)
	b.hero.reflect(b, 100)
	t.check(not core.is_open() and not core.is_reachable(), "posture bypassed anchors")
	boss.part(&"STARBOARD").hurt(1e6, 1)
	t.check(boss.phase == 2 and boss.default_part() == boss.part(&"PORT"), "wrong second anchor")
	core.hurt(1e6, 1)
	t.check(core.share() == 1, "covered core took damage")
	boss.part(&"PORT").hurt(1e6, 1)
	t.check(boss.phase == 3 and boss.attack.id == &"crash", "missing crash")
	t.check(boss.telegraph()[0] == boss.area and boss.area.centre() == boss.flat, "crash warning moved")
	t.run(b, 1.4)
	t.check(not core.is_open() and not boss.is_down(), "early melee window")
	t.run(b, 0.2)
	t.check(core.is_open() and core.is_reachable() and boss.is_down(), "grounded core inaccessible")
	t.check(b.field.height(boss.flat) < floor_y, "impact left no crater")
	t.run(b, 5.7)
	t.check(boss.is_down(), "window closed early")
	t.run(b, 0.4)
	t.check(core.is_open() and not core.is_reachable(), "airborne core should be ranged only")


func test_downdraft_and_ring_counter(t) -> void:
	var b := _battle(t, 2)
	var boss := b.boss
	var left := boss.part(&"PORT")
	var gyros := boss.part(&"GYROS")
	boss.part(&"STARBOARD").hurt(1e6, 1)
	var gust := boss.def.attacks.filter(func(a): return a.id == &"gust")[0] as BossAttackDef
	boss._warn(gust, StrikeArea.circle(Vector2.ZERO, gust.radius))
	t.run(b, 1.7)
	t.check(is_equal_approx(boss.hit_scale(left,boss.flat,false,true), 0.35), "low ground gust")
	b.hero.feather = true
	t.check(is_equal_approx(boss.hit_scale(left,boss.flat,false,true), 0.7), "Feather should resist wind")
	b.hero.feather = false
	gyros.hurt(1e6,1)
	t.check(boss.hit_scale(left,boss.flat,false,true) == 1, "rings still shielding the wing")


func test_bastion_angles_and_ram_interruption(t) -> void:
	var b := _battle(t, 0)
	var boss := b.boss
	var kiln := boss.part(&"CORE")
	var front := boss.flat + boss.forward() * 20
	var rear := boss.flat - boss.forward() * 20
	var commander := b.get_node("Commander") as Commander
	commander.order_attack([b.regiments[3], b.regiments[8]], kiln)
	t.check(b.regiments[3].target == boss.part(&"FACE") and b.regiments[8].target == kiln, "frontal melee crossed the shutter")
	t.check(boss.melee_target(kiln,rear) == kiln, "rear blocked")
	t.check(is_equal_approx(boss.hit_scale(kiln,front,false,true),0.1), "shutter leaked")
	t.check(boss.hit_scale(kiln,front,true,true) == 1, "mortar blocked")
	t.check(boss.hit_scale(kiln,rear,false,false) == 3, "rear attack failed")
	t.check(boss.hit_scale(kiln,boss.flat + Vector2(20,0),false,false) == 1, "flank counted as rear")
	var ram := boss.def.attacks.filter(func(a): return a.id == &"ram")[0] as BossAttackDef
	t.check(not boss._available(ram), "early ram")
	boss.flat.y = -10
	b.tick(0.03)
	t.check(boss.phase == 2 and boss._available(ram), "ram did not unlock")
	boss._warn(ram, boss._options(ram)[0])
	var start := boss.flat
	t.run(b,0.5)
	t.check(boss.flat == start and not boss.sweeping() and boss.area.shape == BossAttackDef.Shape.LANE, "ram telegraph")
	boss.part(&"FACE").hurt(1e6,1)
	front = boss.flat + boss.forward() * 20
	t.check(boss.telegraph().is_empty() and boss.state == Boss.State.RECOVER, "broken shutter did not interrupt")
	t.check(boss.hit_scale(kiln,front,false,true) == 1, "shutter still blocks")


func test_braced_pikes_pin_and_unguarded_keep_falls(t) -> void:
	var b := _battle(t,0)
	var boss := b.boss
	var spears := b.regiments[1]
	boss.flat = spears.middle - Vector2(0,10)
	spears.braced = true
	var at := boss.flat
	b.tick(0.03)
	t.check(is_equal_approx(boss.flat.y - at.y, boss.def.walk_speed * 0.03 * 0.25), "brace did not slow march")
	spears.braced = false
	boss.flat = Vector2(0,30)
	b.tick(0.03)
	t.check(boss.phase == 3 and boss.yaw == 0, "overdrive")
	t.check(t.until(b,func(): return b.over,20), "no loss at the Keep")
	t.check(not b.won and b.soldiers_left() > 0, "a breach must lose even with troops alive")


func test_harvest_relics_follow_the_army(t) -> void:
	var h := Hunt.new()
	for front in [0,2]:
		h.intercept(front).free()
		h.resolve(true)
		h.reward(0)
	var b := h.intercept(1)
	t.check(b.hero.hinge and b.hero.feather and b.hero.relics == 2, "named harvest rewards")
	b.free()


func test_volley_direction_is_measured_at_launch(t) -> void:
	var b := _battle(t, 0)
	var kiln := b.boss.part(&"CORE")
	var gun := b.regiments[7].def
	var mortar := b.regiments[8].def
	var shot := PackedVector3Array([b.field.on_ground(b.boss.flat + Vector2(0,20),2)])
	var before := kiln.hp
	b.shots.volley(shot, kiln, gun, 0)
	shot[0].z -= 40
	b.shots.tick(10)
	t.check(absf(before - kiln.hp - 0.1 * kiln.harm(gun.missile_damage, gun.armor_piercing, true)) < 0.01, "frontal shot bypassed shutter")
	before = kiln.hp
	b.shots.volley(shot, kiln, gun, 10)
	b.shots.tick(20)
	t.check(absf(before - kiln.hp - 3 * kiln.harm(gun.missile_damage, gun.armor_piercing, true)) < 0.01, "no rear critical")
	shot[0].z += 40
	before = kiln.hp
	b.shots.volley(shot, kiln, mortar, 20)
	b.shots.tick(30)
	t.check(absf(before - kiln.hp - kiln.harm(mortar.missile_damage, mortar.armor_piercing)) < 0.01, "mortar was deflected")


func test_frontal_rush_cannot_skip_the_shutter(t) -> void:
	var b := _battle(t, 0)
	Captain.new(b, Captain.Style.RUSH).play(120)
	t.check(b.over and not b.won and b.boss.part(&"CORE").hp > 0, "a frontal rush won")
