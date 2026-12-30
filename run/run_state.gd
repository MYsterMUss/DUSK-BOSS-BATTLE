class_name RunState
extends RefCounted
## One run, without any screen: the army, the level, the ways up and the rewards. Everything random comes from the seed and the
## level, so a saved run goes on exactly where it was, and loading it again does not change what is offered.

enum Kind { FIGHT, ELITE, CAMP, BOSS }
enum Stage { ROUTE, REWARD, WON, LOST }

## One regiment of the army between two fights.
class Troop:
	var def: RegimentDef
	var men := 0
	var experience := 0

## One way up.
class Route:
	var kind := Kind.FIGHT
	var foe: BossDef
	var affixes: Array[AffixDef] = []
	var field_seed := 1

	func title() -> String:
		if kind == Kind.CAMP: return "Camp"
		var name := foe.title
		for a in affixes: name = name.trim_prefix("The ").insert(0, a.title + " ")
		return name

## Exactly one of the three is set, or none: then it is a reinforcement.
class Reward:
	var boon: BoonDef
	var recruit: RegimentDef

	func title() -> String:
		return boon.title if boon else recruit.title if recruit else "Reinforcements"

	func text() -> String:
		if boon: return boon.text
		if recruit: return "%d fresh %s join the army." % [recruit.unit_count, "machines" if recruit.crew > 0 else "men"]
		return "More than half of the fallen are replaced, in every regiment."

var def: RunDef
## Who leads this climb. Null: plain standard bearers.
var hero: HeroDef
var seed_ := 1
var level := 0
var stage := Stage.ROUTE
var picks_left := 0
var troops: Array[Troop] = []
var boons: Array[BoonDef] = []
## Kinds of foes already fought in this run: new ones come first.
var met: Array[StringName] = []
## What happened on each level so far: the id of the foe, or camp.
var path: Array[StringName] = []
## What the last foe left behind. It is among the rewards until it is taken or the army goes up.
var trophy: BoonDef
var kills := 0
var fallen := 0


static func begin(d: RunDef, s: int, h: HeroDef = null) -> RunState:
	var r := RunState.new()
	r.def = d
	r.seed_ = s
	r.hero = h
	for def_ in h.start if h else d.start: r._join(def_)
	if h:
		r._join(h.guard)
		r.boons.append(h.gift)
	return r


func is_last_level() -> bool:
	return level == def.levels() - 1


func has_ended() -> bool:
	return stage in [Stage.WON, Stage.LOST]


# ---- the ways up ----

func routes() -> Array[Route]:
	var out: Array[Route] = []
	var dice := _dice("routes")
	if is_last_level():
		out.append(_route(Kind.BOSS, def.final_boss, 0, dice))
		return out
	var open := def.foes.filter(func(f: BossDef) -> bool: return f.first_level <= level + 1)
	var foes := _shuffled(open.filter(func(f: BossDef) -> bool: return not f.id in met), dice)
	foes.append_array(_shuffled(open.filter(func(f: BossDef) -> bool: return f.id in met), dice))
	var usual := 1 if level + 1 >= def.affix_from else 0
	out.append(_route(Kind.FIGHT, foes[0], usual, dice))
	out.append(_route(Kind.FIGHT if level == 0 else Kind.ELITE, foes[1], usual if level == 0 else usual + 1, dice))
	if level + 1 in def.camp_levels: out.append(_route(Kind.CAMP, null, 0, dice))
	return out


func _route(kind: Kind, foe: BossDef, affixes: int, dice: RandomNumberGenerator) -> Route:
	var r := Route.new()
	r.kind = kind
	r.foe = foe
	r.field_seed = dice.randi_range(1, 99999)
	r.affixes.assign(_shuffled(def.affixes, dice).slice(0, affixes))
	return r


## Rest instead of a fight. The army goes up without a reward.
func camp() -> void:
	path.append(&"camp")
	_heal(def.camp_heal)
	_go_up()


# ---- the fight ----

## Everything battle.tscn needs to know. The files in data/ are never changed, only copies of them.
func battle_def(route: Route) -> BattleDef:
	var b := BattleDef.new()
	b.title = route.title()
	b.land = def.lands[level]
	b.field_seed = route.field_seed
	b.boss = foe_of(route)
	b.boss_at = b.boss.starts_at
	b.rules = def.rules.duplicate()
	for boon in boons: for key in boon.rules_multiply: b.rules.set(key, b.rules.get(key) * boon.rules_multiply[key])
	if hero:
		b.hero = hero
		b.rules.powers = hero.powers
	b.army = _line_up()
	return b


func foe_of(route: Route) -> BossDef:
	var foe: BossDef = route.foe.duplicate()
	foe.title = route.title()
	foe.pips = clampi(1 + level * 3 / def.levels(), 1, 3)
	var health := def.health[level] * (def.elite_health if route.kind == Kind.ELITE else 1.0)
	var damage := def.damage[level]
	var cooldown := 1.0
	var armor := 0.0
	for a in route.affixes:
		health *= a.health
		damage *= a.damage
		cooldown *= a.cooldown
		armor += a.armor
		foe.walk_speed *= a.walk
		foe.terror *= a.terror
	foe.footfall_damage *= damage
	foe.crash_damage *= damage
	var parts: Array[BossPartDef] = []
	for p in foe.parts:
		var q: BossPartDef = p.duplicate()
		q.hp *= health
		if not q.vital: q.armor = minf(90.0, q.armor + armor)
		parts.append(q)
	foe.parts = parts
	var attacks: Array[BossAttackDef] = []
	for a in foe.attacks:
		var c: BossAttackDef = a.duplicate()
		c.damage *= damage
		c.cooldown *= cooldown
		attacks.append(c)
	foe.attacks = attacks
	return foe


## A regiment as it goes into battle: as many men as are left, with its experience and all boons.
func fighter(t: Troop) -> RegimentDef:
	var d := _with_boons(t.def)
	d.unit_count = t.men
	d.melee_attack *= 1.0 + def.veteran_attack * t.experience
	d.missile_damage *= 1.0 + def.veteran_attack * t.experience
	d.melee_defense += def.veteran_defense * t.experience
	d.leader_health *= 1.0 + def.veteran_attack * t.experience
	d.base_leadership = minf(100.0, d.base_leadership + def.veteran_leadership * t.experience)
	return d


func _with_boons(from: RegimentDef) -> RegimentDef:
	var d: RegimentDef = from.duplicate()
	for boon in boons: boon.change(d)
	return d


## Rows by role: spears in front, machines behind. Whoever does not fit into a row stands in the next one.
func _line_up() -> Array[RegimentPlacement]:
	const ROWS: Array[Array] = [[RegimentDef.Role.SPEAR], [RegimentDef.Role.INFANTRY, RegimentDef.Role.CAVALRY], [RegimentDef.Role.SKIRMISHER], [RegimentDef.Role.COMMANDER], [RegimentDef.Role.DIRECT_ARTILLERY], [RegimentDef.Role.ARC_ARTILLERY]]
	const GAP := 4.0
	const WIDE := 130.0
	var at: Dictionary[Troop, RegimentPlacement] = {}
	var z := 4.0
	for roles in ROWS:
		var waiting := troops.filter(func(t: Troop) -> bool: return t.def.role in roles)
		while not waiting.is_empty():
			var row: Array[RegimentPlacement] = []
			var widths: Array[float] = []
			var all := 0.0
			var deep := 0.0
			while not waiting.is_empty():
				var t: Troop = waiting[0]
				var f := t.def.formation
				var files := f.default_files(t.men)
				var wide := f.width(files) + GAP
				if all > 0.0 and all + wide > WIDE: break
				waiting.pop_front()
				var p := RegimentPlacement.new()
				p.def = fighter(t)
				p.files = files
				at[t] = p
				row.append(p)
				widths.append(wide)
				all += wide
				deep = maxf(deep, f.depth(files, t.men))
			var x := -all * 0.5
			for i in row.size():
				row[i].at = Vector2(x + widths[i] * 0.5, z)
				x += widths[i]
			z += deep + GAP
	var out: Array[RegimentPlacement] = []
	for t in troops: out.append(at[t]) # the same order as the army, so results find their regiment
	return out


## What the battle left. Whoever ran off the field comes back, the dead do not.
func after_battle(battle: Battle, route: Route) -> void:
	assert(battle.regiments.size() == troops.size())
	var left: Array[Troop] = []
	for i in troops.size():
		var t := troops[i]
		var men := battle.regiments[i].survivors()
		if t.def.crew == 0: fallen += t.men - men
		t.men = men
		if men == 0 and hero and t.def == hero.guard: t.men = ceili(full(t) * def.hero_returns) # heroes are hard to kill
		if t.men > 0: left.append(t)
	troops = left
	if not battle.won:
		stage = Stage.LOST
		return
	kills += 1
	path.append(route.foe.id)
	if not route.foe.id in met: met.append(route.foe.id)
	trophy = route.foe.relic if not route.foe.relic in boons else null
	if route.kind == Kind.BOSS:
		stage = Stage.WON
		return
	for t in troops: t.experience = mini(def.most_experience, t.experience + 1)
	var share := def.heal
	for boon in boons: share += boon.heal
	_heal(share)
	picks_left = def.elite_picks if route.kind == Kind.ELITE else def.picks
	stage = Stage.REWARD


# ---- rewards ----

## Three different things: somebody new if there is room, otherwise boons, and reinforcements for a worn army.
func rewards() -> Array[Reward]:
	var dice := _dice("rewards %d" % picks_left)
	var out: Array[Reward] = []
	var recruits := hero.recruits if hero else def.recruits
	if troops.size() < def.most_regiments and not recruits.is_empty():
		var r := Reward.new()
		r.recruit = recruits[dice.randi() % recruits.size()]
		out.append(r)
	if strength() < def.refill_below: out.append(Reward.new())
	if trophy and not trophy in boons:
		var r := Reward.new()
		r.boon = trophy
		out.append(r)
	var open := (def.boons + hero.boons if hero else def.boons).filter(func(b: BoonDef) -> bool: return boons.count(b) < b.most and troops.any(func(t: Troop) -> bool: return b.suits(t.def)))
	for b: BoonDef in _shuffled(open, dice):
		if out.size() >= 3: break
		var r := Reward.new()
		r.boon = b
		out.append(r)
	return out


func take(r: Reward) -> void:
	if r.boon: boons.append(r.boon)
	elif r.recruit: _join(r.recruit)
	else: _heal(def.refill_heal)
	picks_left -= 1
	if picks_left <= 0: _go_up()


# ---- the army ----

func full(t: Troop) -> int:
	return t.def.unit_count


## Share of the army that stands, each regiment counted alike.
func strength() -> float:
	var sum := 0.0
	for t in troops: sum += float(t.men) / full(t)
	return sum / maxi(1, troops.size())


func men() -> int:
	var n := 0
	for t in troops: if t.def.crew == 0: n += t.men
	return n


func _join(d: RegimentDef) -> void:
	var t := Troop.new()
	t.def = d
	t.men = d.unit_count
	troops.append(t)


func _heal(share: float) -> void:
	for t in troops: t.men += ceili((full(t) - t.men) * minf(share, 1.0))


func _go_up() -> void:
	level += 1
	picks_left = 0
	trophy = null
	stage = Stage.ROUTE


# ---- chance ----

func _dice(what: String) -> RandomNumberGenerator:
	var d := RandomNumberGenerator.new()
	d.seed = hash("%d %d %s" % [seed_, level, what])
	return d


func _shuffled(from: Array, dice: RandomNumberGenerator) -> Array:
	var out := from.duplicate()
	for i in range(out.size() - 1, 0, -1):
		var j := dice.randi() % (i + 1)
		var keep: Variant = out[i]
		out[i] = out[j]
		out[j] = keep
	return out


# ---- save and load ----

func to_dict() -> Dictionary:
	return {
		seed = seed_, hero = String(hero.id) if hero else "", level = level, stage = stage, picks = picks_left, kills = kills, fallen = fallen,
		boons = boons.map(func(b: BoonDef) -> String: return b.id), met = met.map(func(id: StringName) -> String: return id), path = path.map(func(id: StringName) -> String: return id), trophy = String(trophy.id) if trophy else "",
		troops = troops.map(func(t: Troop) -> Dictionary: return { id = String(t.def.id), men = t.men, experience = t.experience }),
	}


## Null when the save does not fit the game any more.
static func from_dict(d: RunDef, from: Dictionary) -> RunState:
	var r := RunState.new()
	r.def = d
	r.seed_ = int(from.get("seed", 0))
	r.hero = d.hero(StringName(str(from.get("hero", ""))))
	r.level = int(from.get("level", -1))
	r.stage = int(from.get("stage", 0)) as Stage
	r.picks_left = int(from.get("picks", 0))
	r.kills = int(from.get("kills", 0))
	r.fallen = int(from.get("fallen", 0))
	if r.level < 0 or r.level >= d.levels() or not from.get("boons") is Array or not from.get("troops") is Array: return null
	if from.get("path") is Array: for id: Variant in from.path: r.path.append(StringName(str(id)))
	for f in d.foes:
		if from.get("met") is Array and String(f.id) in from.met: r.met.append(f.id)
		if f.relic and String(f.relic.id) == str(from.get("trophy", "")): r.trophy = f.relic
	for id: Variant in from.boons:
		var found := d.all_boons().filter(func(b: BoonDef) -> bool: return String(b.id) == str(id))
		if found.is_empty(): return null
		r.boons.append(found[0])
	for one: Variant in from.troops:
		if not one is Dictionary: return null
		var found := d.all_regiments().filter(func(x: RegimentDef) -> bool: return String(x.id) == str(one.get("id")))
		if found.is_empty(): return null
		var t := Troop.new()
		t.def = found[0]
		t.men = clampi(int(one.get("men", 0)), 1, t.def.unit_count)
		t.experience = clampi(int(one.get("experience", 0)), 0, d.most_experience)
		r.troops.append(t)
	return null if r.troops.is_empty() else r
