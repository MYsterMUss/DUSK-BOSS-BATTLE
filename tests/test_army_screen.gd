extends RefCounted
## What the player sees of an enemy army, and how the mouse points at it.


func _mouse(t, button: MouseButton, down: bool, at: Vector2) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.pressed = down
	e.position = at
	e.global_position = at
	t.root.push_input(e, true)


func _move(t, at: Vector2, held := 0) -> void:
	var e := InputEventMouseMotion.new()
	e.position = at
	e.global_position = at
	e.button_mask = held
	t.root.push_input(e, true)


func _click(t, at: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	_move(t, at)
	_mouse(t, button, true, at)
	_mouse(t, button, false, at)


func _on_screen(b: Battle, p: Vector2, up := 0.9) -> Vector2:
	return (b.get_node("CameraRig") as CameraRig).camera.unproject_position(b.field.on_ground(p, up))


func test_a_click_on_an_enemy_orders_the_attack(t) -> void:
	var b: Battle = t.army_battle("grey_levy", 3)
	var c: Commander = b.commander
	await t.process_frame
	await t.process_frame
	c.select([b.regiments[3]])
	_click(t, c.rig.camera.unproject_position(b.field.on_ground(b.enemies[0].middle, 7.6)))
	t.check(b.regiments[3].target == b.enemies[0], "the ring gave no order")
	c.select([b.regiments[4]])
	_click(t, _on_screen(b, b.enemies[1].soldiers.at(0, 0.0)), MOUSE_BUTTON_RIGHT)
	t.check(b.regiments[4].target == b.enemies[1], "a click on its men gave no order")


func test_nobody_can_choose_an_enemy(t) -> void:
	var b: Battle = t.army_battle("grey_levy", 3)
	await t.process_frame
	_click(t, _on_screen(b, b.enemies[0].middle))
	t.check(b.commander.selected.is_empty(), "a click chose an enemy")
	t.check(b.commander.regiments_in(Rect2(-4000, -4000, 8000, 8000)).all(func(r: Regiment) -> bool: return not r.hostile), "a box chose an enemy")


func test_the_screen_shows_the_army_from_start_to_end(t) -> void:
	var b: Battle = t.army_battle("grey_levy", 8)
	var hud: Hud = b.get_node("Hud")
	await t.process_frame
	t.check(hud.title.text == "The Grey Levy" and hud.parts.get_child_count() == 8, "%s, %d signs" % [hud.title.text, hud.parts.get_child_count()])
	hud.toggle_blueprint()
	b.begin()
	b.enemies[0].spirit.leadership = 0.0
	b.tick(1.0 / 30.0)
	await t.process_frame
	t.check("7 of 8" in hud.condition.text, hud.condition.text)
	for r in b.enemies: r.spirit.leadership = 0.0
	b.tick(1.0 / 30.0)
	await t.process_frame
	t.check(b.won, "it is not over")


func test_the_enemy_under_the_pointer_is_shown(t) -> void:
	var b: Battle = t.army_battle("grey_levy", 3)
	var hud: Hud = b.get_node("Hud")
	await t.process_frame
	await t.process_frame
	_move(t, _on_screen(b, b.enemies[1].soldiers.at(0, 0.0)))
	await t.process_frame
	await t.process_frame
	t.check(b.pointed == b.enemies[1] and b.enemies[1].hovered, "it does not light up")
	t.check(hud.hint.text == b.enemies[1].def.advice, "it says %s" % hud.hint.text)
	_move(t, Vector2(2, 2))
	await t.process_frame
	await t.process_frame
	t.check(not b.enemies[1].hovered and b.pointed == null, "it stays lit")


func test_the_end_names_the_army(t) -> void:
	for wins: bool in [true, false]:
		var b: Battle = t.army_battle("grey_levy", 3)
		var hud: Hud = b.get_node("Hud")
		b.begin()
		for r in b.enemies if wins else b.regiments: r.spirit.leadership = 0.0
		b.tick(1.0 / 30.0)
		hud._show_end(b.won)
		var text := (hud.get_node("%Result") as Label).text + " " + (hud.get_node("%Tally") as Label).text
		t.check("The Grey Levy is beaten" in text if wins else "3 of 3 enemy regiments still stood" in text, text)
		b.free()
