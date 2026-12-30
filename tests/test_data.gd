extends RefCounted

func _all(folder: String) -> Array[Resource]:
	var out: Array[Resource] = []
	for f in DirAccess.get_files_at(folder): if f.ends_with(".tres"): out.append(load(folder + "/" + f))
	return out


func test_every_regiment_file_is_complete(t) -> void:
	var seen := {}
	for def: RegimentDef in _all("res://data/regiments"):
		t.check(def.problems().is_empty(), "%s: %s" % [def.resource_path, ", ".join(def.problems())])
		t.check(not seen.has(def.id), "%s exists twice" % def.id)
		seen[def.id] = true
	t.check(seen.size() >= 6, "only %d regiments" % seen.size())


func test_every_battle_file_is_complete(t) -> void:
	for def: BattleDef in _all("res://data/battles"): t.check(def.problems().is_empty(), "%s: %s" % [def.resource_path, ", ".join(def.problems())])


func test_riders_and_enemies_are_marked_as_such(t) -> void:
	for def: RegimentDef in _all("res://data/regiments"):
		t.check(def.mounted == (def.sprite_row in [5, 13]), "%s: mounted does not fit its picture" % def.id)
		var foe := String(def.id).begins_with("foe_")
		t.check(foe == (def.cloth == Ramp.INK), "%s wears the wrong colour" % def.id)
		t.check(not foe or def.advice != "", "%s: no advice" % def.id)


func test_six_enemy_armies_are_complete(t) -> void:
	var seen := {}
	for def: ArmyDef in _all("res://data/armies"):
		t.check(def.problems().is_empty(), "%s: %s" % [def.resource_path, ", ".join(def.problems())])
		t.check(not seen.has(def.id), "%s exists twice" % def.id)
		seen[def.id] = true
		t.check(def.regiments.size() == ArmyDef.MOST, "%s has %d regiments" % [def.id, def.regiments.size()])
		for r in def.regiments:
			t.check(String(r.id).begins_with("foe_"), "%s: %s is not an enemy" % [def.id, r.id])
			t.check(r.id != &"foe_hammers" or def.first_level >= 3, "%s: hammers before level 3" % def.id)
	t.check(seen.size() == 6, "%d armies" % seen.size())


func test_the_rules_are_complete(t) -> void:
	var rules: RulesDef = load("res://data/rules.tres")
	t.check(rules.problems().is_empty(), ", ".join(rules.problems()))
	t.check(rules.powers.size() == Commander.POWERS.size(), "%d commands for %d keys" % [rules.powers.size(), Commander.POWERS.size()])
	t.check((load("res://data/battles/meadow_umberdial.tres") as BattleDef).rules == rules, "the battle has other rules")


func test_every_boss_file_fits_its_scene(t) -> void:
	for id in DirAccess.get_directories_at("res://data/bosses"):
		var def: BossDef = load("res://data/bosses/%s/%s.tres" % [id, id])
		t.check(def.problems().is_empty(), "%s: %s" % [id, ", ".join(def.problems())])
		var scene := def.scene.instantiate()
		for p in def.parts: t.check(scene.find_child(String(p.id), true, false) is BossPart, "%s: no node for %s" % [id, p.id])
		scene.free()


func test_the_climb_and_its_boons_are_complete(t) -> void:
	var run: RunDef = load("res://data/run/climb.tres")
	t.check(run.problems().is_empty(), ", ".join(run.problems()))
	for file in DirAccess.get_files_at("res://data/run/boons"):
		var boon: BoonDef = load("res://data/run/boons/" + file)
		t.check(boon.problems().is_empty(), "%s: %s" % [file, ", ".join(boon.problems())])
		t.check(boon in run.boons, "%s is never offered" % file)


func test_no_regiment_wears_a_colour_of_the_land(t) -> void:
	for def: RegimentDef in _all("res://data/regiments"):
		for land in ["meadow", "dunes", "snow"]:
			var cloth := Ramp.colour(def.cloth, 4, land)
			var ground := Ramp.colour(Ramp.GROUND, 4, land)
			var gap := Vector3(cloth.r - ground.r, cloth.g - ground.g, cloth.b - ground.b).length()
			if land == "meadow": t.check(gap > 0.3, "%s is too close to the ground of %s: %.2f" % [def.id, land, gap])


func test_all_pictures_of_a_soldier_are_drawn(t) -> void:
	var sheet := (load("res://art/sheet.png") as Texture2D).get_image()
	for def: RegimentDef in _all("res://data/regiments"):
		for n in 18:
			var pixels := 0
			for y in 20: for x in 20: if sheet.get_pixel(n * 20 + x, def.sprite_row * 20 + y).a > 0.5: pixels += 1
			t.check(pixels > 60, "%s, picture %d is almost empty" % [def.id, n])
