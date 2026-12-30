extends RefCounted
## The simulated player against an army.


func test_playing_well_beats_an_army(t) -> void:
	var b: Battle = t.army_battle("grey_levy", 8, 2)
	var seconds := Captain.new(b, Captain.Style.STEADY).play()
	t.check(b.won and seconds > 60.0 and seconds < 240.0, "%s after %.0f s" % ["won" if b.won else "lost", seconds])


func test_rushing_at_an_army_costs_more(t) -> void:
	var left := {}
	for style: Captain.Style in [Captain.Style.STEADY, Captain.Style.RUSH]:
		var b: Battle = t.army_battle("grey_levy", 8, 2)
		Captain.new(b, style).play()
		left[style] = b.soldiers_left() if b.won else 0
		b.free()
	t.check(left[Captain.Style.STEADY] > left[Captain.Style.RUSH], "%s" % left)


func test_an_army_battle_always_ends(t) -> void: # Review Focus 5
	for style: Captain.Style in [Captain.Style.PASSIVE, Captain.Style.RUSH]:
		var b: Battle = t.army_battle("grey_levy", 3, 1)
		Captain.new(b, style).play(420.0)
		t.check(b.over, "%s has no end" % Captain.Style.keys()[style])
		b.free()


func test_two_armies_fit_into_a_frame(t) -> void:
	var b: Battle = t.army_battle("grey_levy", 8, 1)
	var captain := Captain.new(b, Captain.Style.RUSH)
	b.begin()
	captain.think()
	var began := Time.get_ticks_usec()
	for i in 1800: b.tick(1.0 / 60.0)
	var mean := (Time.get_ticks_usec() - began) / 1800.0 / 1000.0
	print("        two armies: %.2f ms a frame (processor only)" % mean)
	t.check(mean < 4.0, "%.2f ms a frame" % mean)
