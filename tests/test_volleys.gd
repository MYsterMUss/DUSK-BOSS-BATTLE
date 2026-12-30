extends RefCounted
## Missiles that come down on regiments.

func test_bows_shoot_the_nearest_without_an_order(t) -> void:
	var b: Battle = t.skirmish(["skirmishers"], ["foe_swords"], 35.0)
	b.begin()
	t.run(b, 12.0)
	t.check(b.enemies[0].count() < 120 and b.regiments[0].count() == 100, "%d and %d" % [b.enemies[0].count(), b.regiments[0].count()])


func test_enemy_bows_shoot_at_us(t) -> void:
	var b: Battle = t.skirmish(["swordsmen"], ["foe_bows"], 35.0)
	b.begin()
	t.run(b, 12.0)
	t.check(b.regiments[0].count() < 120, "nobody was hit")


func test_a_machine_hurts_everybody_where_its_shot_lands(t) -> void:
	for id: String in ["ballista_battery", "trebuchet_battery"]:
		var b: Battle = t.skirmish([id], ["foe_spears"], 60.0)
		b.begin()
		t.run(b, 25.0)
		t.check(b.enemies[0].count() < 117, "%s: %d are left" % [id, b.enemies[0].count()])


func test_what_lands_too_late_hurts_nobody(t) -> void: # Review Focus 3
	var b: Battle = t.skirmish(["skirmishers"], ["foe_swords", "foe_spears"], 35.0)
	b.begin()
	t.until(b, func() -> bool: return not b.shots._flying.is_empty(), 10.0)
	var e := b.shots._flying[0].target as Regiment
	for i in e.soldiers.ranks: e.soldiers.vanish(i)
	e.soldiers.ranks.clear()
	var other: Regiment = b.enemies[0] if e == b.enemies[1] else b.enemies[1]
	b.regiments[0]._reload = 1e6
	t.run(b, 4.0)
	t.check(b.shots._flying.is_empty() and other.count() == 120, "it hit somebody else")
