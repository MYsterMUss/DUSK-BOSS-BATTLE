class_name Ascent
extends RefCounted
## A five-floor expedition. The seed fixes the route, encounters and relic drafts.
## All encounter stats are isolated from the authored Hunt resources.

enum Phase { CAMP, BATTLE, REWARD, WON, LOST }
const SUMMIT := 5
const ROOMS := ["Outer steps", "Sunken hall", "Star bridge", "Crown guard", "The summit"]
const BIOMES := ["dunes", "meadow", "snow"]
const FOES := ["Mortar", "Lancer", "Crusher", "Oracle"]
const TIPS := [
	"Mortar shells land in circles. Move or cast Dome.",
	"Lancers strike the whole marked lane. Step to the side.",
	"Crushers slam the ground nearby. Keep your archers back.",
	"Oracles sweep a beam across your line. Cast Dome or scatter."
]
const BOONS := [
	["Sunsteel", "All melee attacks and charges deal 30% more damage."],
	["Quickstrings", "Ranged troops and siege engines reload 18% faster."],
	["Ironheart", "Every soldier and siege engine gains 25% health."],
	["Windstep", "All regiments move 20% faster."],
	["Star lens", "All attacks gain 15 points of armour piercing."],
	["Moonwell", "Vaelor regenerates 2 extra Focus per second."],
	["Rampart hinge", "Braced spears gain 25 armour and resist frontal knockback."],
	["Sky feather", "Projectiles fly 20% faster and ignore wind penalties."],
	["Stormglass", "All ranged attacks deal 20% more damage."],
]

var run_seed: int
var level := 1
var phase := Phase.CAMP
var final_index: int
var enemies: Array[BossDef] = []
var lands: Array[String] = []
var relics: Array[int] = []
var choices: Array[int] = []
var seconds := 0.0
var survivors := 0
var _rng := RandomNumberGenerator.new()


func _init(number := -1) -> void:
	run_seed = number if number >= 0 else randi_range(10000, 99999)
	_rng.seed = run_seed
	final_index = _rng.randi_range(0, 2)
	var land := _rng.randi_range(0, 2)
	for i in range(1,SUMMIT):
		lands.append(BIOMES[land])
		enemies.append(_guards(i))
		land = (land + _rng.randi_range(1,2)) % BIOMES.size()
	lands.append(BIOMES[final_index])
	enemies.append(Hunt.TITANS[final_index])


func _guards(stage: int) -> BossDef:
	var d := BossDef.new()
	d.id = &"sentries"
	d.title = ROOMS[stage-1]
	d.scene = preload("res://bosses/sentries/sentries.tscn")
	d.stagger_seconds = 1.8
	d.walk_speed = 2.6
	d.keep_distance = 12
	d.pips = mini(3, stage)
	d.tactics = "Destroy every sentry. Each one you break removes its attack."
	var pool := [0,1,2,3]
	var count: int = [2,3,3,4][stage-1]
	for i in count:
		var index: int = pool.pop_at(_rng.randi_range(0, pool.size()-1))
		var p := BossPartDef.new()
		p.title = FOES[index]
		p.id = StringName(p.title.to_upper())
		p.vital = true
		p.hp = [12000, 16500, 23500, 30000][stage-1]
		p.armor = 12 + stage * 6
		p.foot_radius = 4
		p.advice = TIPS[index]
		d.parts.append(p)
		var attack := BossAttackDef.new()
		attack.id = p.id
		attack.needs_part = p.id
		attack.windup = 2.7 - 0.2 * stage
		attack.max_range = 110
		attack.damage = 90 + 16 * stage
		attack.worth = 1
		attack.cooldown = 5.0
		attack.warning = p.advice
		match p.title:
			"Mortar":
				attack.radius = 10
				attack.projectile = true
			"Lancer":
				attack.shape = BossAttackDef.Shape.LANE
				attack.sweep = false
				attack.length = 34
				attack.width = 9
			"Crusher":
				attack.aim = BossAttackDef.Aim.SELF
				attack.radius = 17
				attack.damage *= 1.5
			"Oracle":
				attack.shape = BossAttackDef.Shape.LANE
				attack.width = 7
				attack.length = 42
				attack.active = 1.6
				attack.damage *= 0.7
		d.attacks.append(attack)
	return d


func deploy() -> Battle:
	if phase != Phase.CAMP: return null
	phase = Phase.BATTLE
	var b := Hunt.encounter(enemies[level-1], lands[level-1], run_seed + level)
	b.floor_number = level
	for place in b.def.army:
		var troop := place.def.duplicate() as RegimentDef
		place.def = troop
		if 0 in relics:
			troop.melee_attack *= 1.3
			troop.anti_large_bonus *= 1.3
			troop.charge_bonus *= 1.3
		if 1 in relics: troop.reload_seconds *= 0.82
		if 2 in relics: troop.hp_per_soldier *= 1.25
		if 3 in relics: troop.move_speed *= 1.2
		if 8 in relics: troop.missile_damage *= 1.2
	b.hero.intel = 4 in relics
	b.hero.relics = 2 if 5 in relics else 0
	b.hero.hinge = 6 in relics
	b.hero.feather = 7 in relics
	return b


func withdraw() -> void:
	if phase == Phase.BATTLE: phase = Phase.CAMP


func resolve(won: bool, time: float, remaining: int) -> void:
	if phase != Phase.BATTLE: return
	seconds += time
	survivors = remaining
	if not won:
		phase = Phase.LOST
	elif level == SUMMIT:
		phase = Phase.WON
	else:
		phase = Phase.REWARD
		var pool := range(BOONS.size())
		for id in relics: pool.erase(id)
		for i in 3: choices.append(pool.pop_at(_rng.randi_range(0, pool.size()-1)))


func choose(id: int) -> void:
	if phase != Phase.REWARD or id not in choices: return
	relics.append(id)
	choices.clear()
	level += 1
	phase = Phase.CAMP
