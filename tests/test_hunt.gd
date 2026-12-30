extends RefCounted

func test_hero_catalogue(t) -> void:
	for key in ["vaelor", "vance", "temur", "syla"]:
		var hero: HeroDef = load("res://data/heroes/%s.tres" % key)
		t.check(hero.abilities.size() == 4 and not hero.faction.is_empty(), key)
		for skill in hero.abilities: t.check(skill.focus > 0 and skill.cooldown > 0 and skill.effect != "", skill.title)


func test_hunt_branches(t) -> void:
	var h := Hunt.new()
	h.wait_turn()
	h.wait_turn()
	t.check(h.positions == [3,4,5], "routes")
	var b := h.intercept(1)
	t.check(b.hero.hardened and b.def.land == "meadow", "ignored boss evolves")
	b.free()
	h.resolve(true)
	h.reward(2)
	t.check(h.walls == 2 and h.positions == [1,-1,2], "fortify")
	h.intercept(0).free()
	h.resolve(true)
	h.reward(1)
	t.check(h.walls == 1 and h.intel, "breach")
	b = h.intercept(2)
	t.check(b.hero.intel and b.hero.hardened, "traits persist")
	b.free()
	h.resolve(true)
	h.reward(0)
	t.check(h.phase == Hunt.Phase.WON and h.relics == 1, "victory")
	h = Hunt.new()
	for i in 4: h.wait_turn()
	t.check(h.phase == Hunt.Phase.LOST, "unopposed march")


func test_astral_combat(t) -> void:
	var h := Hunt.new()
	var b := h.intercept(1)
	t.root.add_child(b)
	b.set_process(false)
	b.begin()
	var chest := b.boss.part(&"CHEST")
	var core := b.boss.part(&"CORE")
	var hero := b.hero
	var r := b.regiments[1]
	var at := r.middle
	var before := chest.harm(100,0)
	t.check(hero.cast(0,b,at,chest) and chest.harm(100,0) > before, "mark")
	t.check(hero.cast(1,b,at,null) and not hero.cast(1,b,at,null), "dome cooldown")
	t.check(hero.focus == 55, "focus charged once")
	var pos := r.soldiers.at(0,b.clock.now)
	var hp := r.soldiers.hp[0]
	r.suffer(StrikeArea.circle(pos,10),13,0,0,true)
	t.check(is_equal_approx(hp - r.soldiers.hp[0],4), "60% beam protection")
	r = b.regiments[0]
	r.braced = true
	hero.posture = 99
	r.suffer(StrikeArea.circle(r.middle,25),1,1,0)
	t.check(b.boss.is_down() and core.is_open() and hero.posture == 0, "brace exposes core")
	t.check(hero.cast(2,b,at,null), "anchor")
	t.run(b,5.2)
	t.check(b.boss.is_down(), "anchor extends stagger")
	t.run(b,2.5)
	t.check(not core.is_open(), "chest protects core again")
	hero.focus = 100
	t.check(not hero.cast(3,b,at,chest), "healthy plate protected")
	chest.hp = chest.def.hp * 0.39
	t.check(hero.cast(3,b,at,chest) and chest.is_broken(), "prism")


func test_map_to_salvage(t) -> void:
	var map = load("res://campaign/map.tscn").instantiate()
	t.root.add_child(map)
	for page in [0,1,2,3,-1]: map._browse(page)
	await t.process_frame
	var input = load("res://tests/test_input.gd").new()
	for child in map.panel.get_children():
		if child is Button and child.text.begins_with("Grassy River"):
			input._click(t, child.get_global_rect().get_center())
	await t.process_frame
	var b := map.get_node_or_null("Battle") as Battle
	t.check(b != null, "map click starts deployment")
	if b:
		var hud := b.get_node("Hud") as Hud
		input._key(t, KEY_TAB)
		t.check(hud.blueprint.visible, "open intel")
		input._key(t, KEY_TAB)
		input._key(t, KEY_1)
		input._key(t, KEY_F)
		t.check(b.regiments[0].braced, "brace input")
		b.set_process(false)
		var seconds := Captain.new(b, Captain.Style.STEADY).play()
		t.check(b.won, "Astral army lost at %ds" % seconds)
		await t.create_timer(2.2,true,false,true).timeout
		t.check(map.hunt.phase == Hunt.Phase.SALVAGE and map.panel.is_visible_in_tree(), "salvage appears")
	map.free()


func test_three_interceptions(t) -> void:
	var h := Hunt.new()
	for index in [0,1,2]:
		var b := h.intercept(index)
		t.root.add_child(b)
		b.set_process(false)
		Captain.new(b, Captain.Style.STEADY).play()
		t.check(b.won, "failed on " + b.def.land)
		h.resolve(b.won)
		b.free()
		if h.phase != Hunt.Phase.SALVAGE: return
		h.reward([1,0,2][index])
	t.check(h.phase == Hunt.Phase.WON, "hunt complete")
