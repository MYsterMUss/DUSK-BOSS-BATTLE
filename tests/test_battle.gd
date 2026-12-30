extends RefCounted

func test_playing_the_way_the_boss_asks_for_wins(t) -> void:
	var b: Battle = t.battle(2)
	var seconds := Captain.new(b, Captain.Style.STEADY).play()
	t.check(b.won, "it was lost after %.0f s" % seconds)
	t.check(seconds > 120.0 and seconds < 330.0, "it took %.0f s" % seconds)
	t.check(b.soldiers_left() > 100, "only %d are left" % b.soldiers_left())


func test_formations_are_worth_the_trouble(t) -> void:
	var with: Battle = t.battle(5)
	var quick := Captain.new(with, Captain.Style.STEADY).play()
	var without: Battle = t.battle(5)
	var slow := Captain.new(without, Captain.Style.LINES).play()
	t.check(with.won and quick < slow, "with them %.0f s, without them %.0f s" % [quick, slow])


func test_rushing_in_loses(t) -> void:
	var b: Battle = t.battle(1)
	Captain.new(b, Captain.Style.RUSH).play()
	t.check(b.over and not b.won, "it was won")


func test_doing_nothing_loses(t) -> void:
	var b: Battle = t.battle(1)
	Captain.new(b, Captain.Style.PASSIVE).play()
	t.check(b.over and not b.won, "it was won")


func test_nobody_leaves_the_field_and_no_number_breaks(t) -> void:
	var b: Battle = t.battle(3)
	Captain.new(b, Captain.Style.RUSH).play(60.0)
	for r in b.regiments:
		for i in r.soldiers.count:
			var p := r.soldiers.at(i, b.clock.now)
			t.check(p.is_finite() and maxf(absf(p.x), absf(p.y)) <= Battlefield.PLAY + 0.01, "%s: a soldier is at %s" % [r.def.id, p])


func test_three_thousand_soldiers_fit_into_a_frame(t) -> void:
	var b: Battle = t.battle(1)
	b.queue_free()
	await t.process_frame
	var big: Battle = load("res://battle/battle.tscn").instantiate()
	big.def = big.def.duplicate()
	var army: Array[RegimentPlacement] = []
	for n in 26:
		var p := RegimentPlacement.new()
		p.def = load("res://data/regiments/spear_guard.tres") if n % 2 else load("res://data/regiments/swordsmen.tres")
		p.at = Vector2(n % 6 * 26 - 65, 6 + n / 6 * 10)
		army.append(p)
	big.def.army = army
	t.root.add_child(big)
	big.set_process(false)
	Captain.new(big, Captain.Style.RUSH).think()
	big.begin()
	(big.get_node("Commander") as Commander).order_attack(big.regiments, big.boss.part(&"FEET"))
	var worst := 0
	var began := Time.get_ticks_usec()
	for i in 600:
		var from := Time.get_ticks_usec()
		big.tick(1.0 / 60.0)
		worst = maxi(worst, Time.get_ticks_usec() - from)
	var mean := (Time.get_ticks_usec() - began) / 600.0 / 1000.0
	print("        %d soldiers: %.2f ms a frame, worst %.1f ms (processor only)" % [26 * 120, mean, worst / 1000.0])
	t.check(mean < 4.0, "%.2f ms a frame" % mean)
