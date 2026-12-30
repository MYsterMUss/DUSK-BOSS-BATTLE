extends RefCounted
## The same events a mouse and a keyboard send.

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


func _key(t, code: Key, ctrl := false) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.keycode = code
		e.pressed = down
		e.ctrl_pressed = ctrl
		t.root.push_input(e, true)


func _on_screen(b: Battle, p: Vector2, up := 0.9) -> Vector2:
	return (b.get_node("CameraRig") as CameraRig).camera.unproject_position(b.field.on_ground(p, up))


func test_click_box_and_groups_choose_regiments(t) -> void:
	var b: Battle = t.battle()
	var c: Commander = b.get_node("Commander")
	await t.process_frame
	_click(t, _on_screen(b, b.regiments[1].middle))
	t.check(c.selected == ([b.regiments[1]] as Array[Regiment]), "a click chose %d regiments" % c.selected.size())
	_key(t, KEY_4, true)
	_key(t, KEY_ESCAPE)
	t.check(c.selected.is_empty(), "Escape did not clear the choice")
	_key(t, KEY_4)
	t.check(c.selected == ([b.regiments[1]] as Array[Regiment]), "control group 4 is lost")
	var box := Rect2(_on_screen(b, b.regiments[0].middle), Vector2.ZERO)
	for r: Regiment in [b.regiments[0], b.regiments[1]]: for i in r.soldiers.count: box = box.expand(_on_screen(b, r.soldiers.at(i, 0.0)))
	var from := box.position - Vector2(4, 4)
	var to := box.end + Vector2(4, 4)
	_mouse(t, MOUSE_BUTTON_LEFT, true, from)
	_move(t, to, MOUSE_BUTTON_MASK_LEFT)
	_mouse(t, MOUSE_BUTTON_LEFT, false, to)
	t.check(b.regiments[0] in c.selected and b.regiments[1] in c.selected and not b.regiments[8] in c.selected, "a box chose %d regiments" % c.selected.size())
	_key(t, KEY_ESCAPE)
	_key(t, KEY_A, true)
	t.check(c.selected.size() == b.regiments.size(), "Ctrl+A chose %d regiments" % c.selected.size())


func test_h_stops_a_march(t) -> void:
	var b: Battle = t.battle()
	var c: Commander = b.get_node("Commander")
	b.begin()
	c.select([b.regiments[0]])
	c.order_point(c.selected, Vector2(-30, 60))
	t.run(b, 1.0)
	_key(t, KEY_H)
	t.check(b.regiments[0].order == Regiment.Order.HOLD, "it marches on")


func test_right_drag_draws_the_line_the_regiment_then_takes(t) -> void:
	var b: Battle = t.battle()
	var c: Commander = b.get_node("Commander")
	await t.process_frame
	var r := b.regiments[1]
	c.select([r])
	var left := _on_screen(b, Vector2(-14, 4), 0.0)
	var right := _on_screen(b, Vector2(10, 4), 0.0)
	_mouse(t, MOUSE_BUTTON_RIGHT, true, left)
	_move(t, left.lerp(right, 0.5), MOUSE_BUTTON_MASK_RIGHT)
	_move(t, right, MOUSE_BUTTON_MASK_RIGHT)
	t.check(c.preview.multimesh.instance_count == 120, "the preview shows %d places" % c.preview.multimesh.instance_count)
	var shown := c._plan[r].places(120)
	_mouse(t, MOUSE_BUTTON_RIGHT, false, right)
	t.check(c.preview.multimesh.instance_count == 0, "the preview stays")
	var worst := 0.0
	for k in 120: worst = maxf(worst, r.soldiers.at(r.soldiers.ranks[k], 0.0).distance_to(shown[k]))
	t.check(worst < 0.01, "they stand %.2f from the preview" % worst)
	t.check(absf(shown[0].x + 14.0) < 1.5, "the line starts at x %.1f" % shown[0].x)


func test_orders_count_during_the_tactical_pause(t) -> void:
	var b: Battle = t.battle()
	var c: Commander = b.get_node("Commander")
	await t.process_frame
	_key(t, KEY_SPACE)
	t.check(b.started and not b.clock.paused and Engine.time_scale == 1.0, "Space does not start the battle")
	t.run(b, 1.0)
	_key(t, KEY_SPACE)
	t.check(b.clock.paused and Engine.time_scale == 0.0, "Space does not pause")
	c.select([b.regiments[0]])
	_click(t, _on_screen(b, Vector2(-34, 30), 0.0), MOUSE_BUTTON_RIGHT)
	t.check(b.regiments[0].order == Regiment.Order.MOVE, "the order was not taken")
	var at := b.regiments[0].soldiers.at(0, b.clock.now)
	b.set_process(true)
	for i in 5: await t.process_frame
	t.check(b.regiments[0].soldiers.at(0, b.clock.now) == at, "somebody moved during the pause")
	b.set_process(false)
	_key(t, KEY_TAB)
	t.check(not b.clock.paused and b.clock.speed == 2.0 and Engine.time_scale == 2.0, "Tab does not go to double speed")
	_key(t, KEY_TAB)
	t.check(b.clock.speed == 0.5, "Tab does not go on to half speed")
	b.clock.set_speed(1.0)


func test_a_click_on_the_chest_and_on_the_core_orders_an_attack(t) -> void:
	var b: Battle = t.battle()
	var c: Commander = b.get_node("Commander")
	b.begin()
	(b.get_node("CameraRig") as CameraRig).focus = Vector2(0, -26) # away from the signs at the top
	(b.get_node("CameraRig") as CameraRig).look(0.0)
	await t.process_frame
	var signs: Signs = b.get_node("Hud/Signs")
	var chest := b.boss.part(&"CHEST")
	c.select([b.regiments[7]])
	var spot := c.rig.camera.unproject_position(chest.heart(0))
	t.check(signs.part_at(spot) == chest, "no ring on the chest")
	_click(t, spot)
	t.check(b.regiments[7].target == chest, "the click gave no order")
	var plate: StoneBlock = chest.blocks[1]
	var hit := b.boss.pick(c.rig.camera.global_position, (plate.global_position - c.rig.camera.global_position).normalized())
	t.check(hit == chest, "the stone itself cannot be clicked")
	t.check(signs.part_at(c.rig.camera.unproject_position(b.boss.part(&"CORE").heart(0))) != b.boss.part(&"CORE"), "the covered core has a ring")
	chest.hurt(1e6, 1.0)
	t.run(b, 1.5)
	await t.process_frame
	await t.process_frame
	var core := b.boss.part(&"CORE")
	c.select([b.regiments[0]])
	_click(t, c.rig.camera.unproject_position(core.heart(0)))
	t.check(b.regiments[0].target == core, "the open core cannot be clicked")


func test_keys_and_buttons_change_the_formation(t) -> void:
	var b: Battle = t.battle()
	var c: Commander = b.get_node("Commander")
	var hud: Hud = b.get_node("Hud")
	await t.process_frame
	t.check(not hud.forms.visible, "buttons without a choice")
	c.select([b.regiments[1]])
	await t.process_frame
	t.check(hud.forms.visible and hud.forms.get_child_count() == 5, "%d buttons" % hud.forms.get_child_count())
	_key(t, KEY_X)
	t.check(b.regiments[1].form.id == &"square", "X gives %s" % b.regiments[1].form.id)
	await t.process_frame
	t.check(hud._forms[&"square"].button_pressed and hud._forms[&"wedge"].disabled, "the buttons do not show it")
	hud._forms[&"loose"].pressed.emit()
	t.check(b.regiments[1].form.id == &"loose", "the button gives %s" % b.regiments[1].form.id)
	_key(t, KEY_C)
	t.check(b.regiments[1].form == b.regiments[1].def.formation, "C does not end it")
	_key(t, KEY_0)
	t.check(c.selected == ([b.regiments[9]] as Array[Regiment]), "0 does not choose the tenth regiment")


func test_formations_change_during_the_tactical_pause(t) -> void:
	var b: Battle = t.battle()
	var c: Commander = b.get_node("Commander")
	await t.process_frame
	b.begin()
	t.run(b, 1.0)
	b.clock.paused = true
	c.select([b.regiments[3]])
	_key(t, KEY_V)
	t.check(b.regiments[3].form.id == &"wedge" and b.regiments[3].is_marching(), "the order was not taken")


func test_the_keys_of_the_commands_work_and_the_buttons_know_when(t) -> void:
	var b: Battle = t.battle()
	var hud: Hud = b.get_node("Hud")
	await t.process_frame
	var rally := b.powers.known[0]
	t.check(hud._powers.size() == 4 and hud._powers[rally].disabled, "commands before the battle")
	b.begin()
	b.powers.resolve = 50.0
	await t.process_frame
	t.check(not hud._powers[rally].disabled, "50 resolve is enough")
	_key(t, KEY_R)
	t.check(is_equal_approx(b.powers.resolve, 50.0 - rally.cost), "R did nothing")
	await t.process_frame
	t.check(hud._powers[rally].disabled, "it cannot be paid twice")
	hud._powers[rally].pressed.emit()
	t.check(is_equal_approx(b.powers.resolve, 50.0 - rally.cost) and "resolve" in hud.news.text, "it says %s" % hud.news.text)


func test_the_cards_say_what_each_regiment_does(t) -> void:
	var b: Battle = t.battle()
	var hud: Hud = b.get_node("Hud")
	var status := func(n: int) -> String: return (hud._cards[b.regiments[n]].get_node("%Status") as Label).text
	b.begin()
	b.boss.state = Boss.State.WAIT
	b.regiments[0].attack(b.boss.part(&"LEGS"))
	b.regiments[1].move_to(Placement.new(b.regiments[1].form, Vector2(0, 50), Vector2(0, -1), 20))
	b.regiments[2].spirit.leadership = 0.0
	b.tick(1.0 / 30.0)
	await t.process_frame
	await t.process_frame
	t.check([status.call(0), status.call(1), status.call(2), status.call(3)] == ["To legs", "Moving", "Running!", "Line"], "%s, %s, %s, %s" % [status.call(0), status.call(1), status.call(2), status.call(3)])
