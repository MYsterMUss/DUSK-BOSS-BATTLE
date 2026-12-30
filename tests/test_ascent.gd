extends RefCounted

const INPUT := preload("res://tests/test_input.gd")


func test_seeded_climb_and_relic_drafts(t) -> void:
	var a := Ascent.new(3617)
	var b := Ascent.new(3617)
	t.check(a.lands == b.lands and a.final_index == b.final_index, "reproducible route")
	for stage in range(1,Ascent.SUMMIT+1):
		var enemy := a.enemies[stage-1]
		t.check(enemy.problems().is_empty(), str(enemy.problems()))
		t.check((enemy in Hunt.TITANS) == (stage == Ascent.SUMMIT), "only the summit has a titan")
		for run in [a,b]:
			var scene: Battle = run.deploy()
			t.check(run.deploy() == null, "cannot deploy twice")
			scene.free()
			run.resolve(true, 12.0, 511)
		if stage < Ascent.SUMMIT:
			t.check(a.choices == b.choices and a.choices.size() == 3, "repeatable draft")
			var unique := {}
			for id in a.choices:
				t.check(id not in a.relics, "a relic cannot be taken twice")
				unique[id] = true
			t.check(unique.size() == 3, "three distinct choices")
			a.choose(-1)
			t.check(a.level == stage and a.deploy() == null, "must pick a valid reward before advancing")
			a.choose(a.choices[0])
			b.choose(b.choices[0])
	t.check(a.relics.size() == 4 and a.seconds == 60 and a.phase == Ascent.Phase.WON, "summit win finishes the run")
	t.check(a.deploy() == null and a.choices.is_empty(), "no floor six")


func test_loss_and_relic_isolation(t) -> void:
	var run := Ascent.new(11)
	run.relics.assign([0,1,2,3,4,5,6,7,8])
	var b := run.deploy()
	var original: RegimentDef = load("res://data/regiments/meridian.tres")
	var boosted := b.def.army[0].def
	t.check(boosted.melee_attack > original.melee_attack and boosted.hp_per_soldier > original.hp_per_soldier, "buffed soldiers")
	t.check(b.hero.intel and b.hero.hinge and b.hero.feather and b.hero.relics == 2, "hero perks")
	b.free()
	run.resolve(false,34,0)
	t.check(run.phase == Ascent.Phase.LOST and run.deploy() == null, "defeat ends the run")
	var fresh := Ascent.new()
	b = fresh.deploy()
	t.check(fresh.level == 1 and fresh.relics.is_empty(), "restart from scratch")
	t.check(b.def.army[0].def.hp_per_soldier == original.hp_per_soldier and not b.hero.intel, "no leaked upgrades")
	b.free()


func test_floor_battle_and_attack_sources(t) -> void:
	var run := Ascent.new(47231)
	var b := run.deploy()
	t.root.add_child(b)
	b.set_process(false)
	var boss := b.boss
	t.check(boss.parts.size() == 2, "first floor sentries")
	b.begin()
	var p := boss.parts[0]
	p.hurt(1e7,1.0)
	t.check(not b.over and boss.default_part() != p, "destroying one sentry does not win the floor")
	t.check(boss.parts[1].is_open(), "other guard still targetable")
	Captain.new(b, Captain.Style.STEADY).play(120)
	t.check(b.won and boss.parts[1].is_broken(), "the last guard ends the floor")


func _button(parent: Node, prefix: String) -> Button:
	for child in parent.find_children("*","Button",true,false):
		if child.text.begins_with(prefix): return child
	return null


func test_map_switch_and_deployment_navigation(t) -> void:
	var map = load("res://campaign/spire.tscn").instantiate()
	t.root.add_child(map)
	var input := INPUT.new()
	var number: int = map.run.run_seed
	await t.process_frame
	for label in ["The Great Hunt","Astral Spire","Classic skirmish","<   Return","Enter floor","<   Return"]:
		var button := _button(map,label)
		t.check(button != null and button.is_visible_in_tree(), label)
		if not button: break
		input._click(t,button.get_global_rect().get_center())
		await t.process_frame
		await t.process_frame
	t.check(map.run.phase == Ascent.Phase.CAMP and map.run.run_seed == number and map.run.level == 1, "same run after withdrawing")
	t.check(not map.has_node("Battle") and map.panel.is_visible_in_tree(), "back on map")
	map.free()


func test_mouse_abilities_pause_and_blueprint(t) -> void:
	var b := Ascent.new(42).deploy()
	t.root.add_child(b)
	b.set_process(false)
	var hud: Hud = b.get_node("Hud")
	var input := INPUT.new()
	await t.process_frame
	await t.process_frame
	input._click(t,hud.cards.get_child(0).get_global_rect().get_center())
	input._click(t,_button(hud,"[F]").get_global_rect().get_center())
	t.check(b.regiments[0].selected and b.regiments[0].braced, "mouse selection and brace")
	input._click(t,_button(hud,"[Tab]").get_global_rect().get_center())
	t.check(hud.blueprint.visible, "blueprint button")
	input._key(t,KEY_ESCAPE)
	t.check(not hud.blueprint.visible, "close inspection")
	input._click(t,hud.start.get_global_rect().get_center())
	t.check(b.started and hud.speeds.visible and not hud.start.visible, "speed controls replace launch")
	var dome := hud.dock.get_child(2) as Button
	input._click(t,dome.get_global_rect().get_center())
	t.check(hud.commander.aiming_skill == 1,"mouse cast armed")
	var spot: Vector2 = t.root.get_visible_rect().get_center()
	input._click(t,spot,MOUSE_BUTTON_RIGHT)
	t.check(hud.commander.aiming_skill == -1 and b.hero.focus == 100, "cancel without charging Focus")
	input._click(t,dome.get_global_rect().get_center())
	input._click(t,spot)
	t.check(b.hero.dome_until > 0 and b.hero.focus == 75, "dome activated once")
	input._key(t,KEY_SPACE)
	t.check(b.clock.paused and not hud.get_node("Screen/Back").visible, "no free retreat after launch")
