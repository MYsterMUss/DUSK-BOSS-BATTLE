class_name Hunt
extends RefCounted

enum Phase { MAP, BATTLE, SALVAGE, WON, LOST }
const NAMES := ["Capital Keep", "West Gate", "East Gate", "Glass Pass", "River Ford", "Ice Bridge", "Ember Basin", "Fungal Hollow", "Glacial Ridge", "Desert Canyon", "Grassy River", "White Spire"]
const NEXT := [-1, 0, 0, 1, 1, 2, 3, 4, 5, 6, 7, 8]
const LAND := ["meadow","dunes","snow","dunes","meadow","snow","dunes","meadow","snow","dunes","meadow","snow"]
const ROSTER := ["meridian","meridian","meridian","solstice","solstice","astrolabe","prism","helio","orrery"]
const TITANS: Array[BossDef] = [
	preload("res://data/bosses/bastion/bastion.tres"),
	preload("res://data/bosses/trilith/trilith.tres"),
	preload("res://data/bosses/orrery/orrery.tres")
]
var feather := false
var hinge := false
var positions := [9, 10, 11]
var age := [0, 0, 0]
var phase := Phase.MAP
var turn := 1
var target := -1
var walls := 1
var intel := false
var relics := 0


func intercept(index: int) -> Battle:
	if phase != Phase.MAP or index < 0 or index >= positions.size() or positions[index] < 0: return null
	target = index
	phase = Phase.BATTLE
	var b := encounter(TITANS[index], LAND[positions[index]], 11 * turn + positions[index])
	b.hero.hardened = age[index] >= 2
	b.hero.intel = intel
	b.hero.feather = feather
	b.hero.hinge = hinge
	b.hero.relics = relics
	return b


static func encounter(enemy: BossDef, terrain: String, terrain_seed: int) -> Battle:
	var b: Battle = preload("res://battle/battle.tscn").instantiate()
	b.def = b.def.duplicate()
	b.def.boss = enemy
	b.def.land = terrain
	b.def.field_seed = terrain_seed
	for i in ROSTER.size():
		var place := b.def.army[i].duplicate() as RegimentPlacement
		place.def = load("res://data/regiments/%s.tres" % ROSTER[i])
		b.def.army[i] = place
	b.hero = Vaelor.new()
	return b


func withdraw() -> void:
	if phase != Phase.BATTLE: return
	target = -1
	phase = Phase.MAP


func resolve(won: bool) -> void:
	if phase != Phase.BATTLE: return
	if won:
		positions[target] = -1
		phase = Phase.SALVAGE
	else:
		walls -= 1
		_advance()


func reward(choice: int) -> void:
	if phase != Phase.SALVAGE: return
	match choice:
		0:
			relics += 1
			match TITANS[target].id:
				&"orrery": feather = true
				&"bastion": hinge = true
		1:
			if intel: return
			intel = true
		2: walls += 1
		_: return
	_advance()


func wait_turn() -> void:
	if phase == Phase.MAP: _advance()


func _advance() -> void:
	turn += 1
	phase = Phase.WON
	for i in positions.size():
		if positions[i] < 0: continue
		phase = Phase.MAP
		age[i] += 1
		var next: int = NEXT[positions[i]]
		if next == 0:
			walls -= 1
			positions[i] = i + 6
		else: positions[i] = next
	if walls <= 0:
		walls = 0
		phase = Phase.LOST
