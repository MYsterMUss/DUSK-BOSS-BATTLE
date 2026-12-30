class_name Captain
extends RefCounted
## A simulated player, for tests and for tuning the numbers. Uses the same orders as the mouse.
## PASSIVE never gives an order. RUSH sends everybody at once and never looks back.
## STEADY plays the way the boss asks for: braced squares pin the feet, machines crack the shell from afar, everybody leaves the
## marks, wedges charge while it is down. The standard stays close behind, and whoever wavers or is exhausted rests there.

## LINES plays like STEADY, but never changes a formation: it shows what the formations are worth.
## SLOW plays like STEADY, but looks at the battle only every two seconds, like a person with a lot to watch.
enum Style { PASSIVE, RUSH, STEADY, LINES, SLOW }

var battle: Battle
var commander: Commander
var style := Style.STEADY

var _next := 0.0
var _away: Dictionary[Regiment, bool] = {}
var _rests: Dictionary[Regiment, bool] = {}
var _formed := false


func _init(b: Battle, s: Style) -> void:
	battle = b
	commander = b.get_node("Commander")
	style = s


func _some(roles: Array) -> Array[Regiment]:
	return battle.regiments.filter(func(r: Regiment) -> bool: return r.is_alive() and r.def.role in roles)


func think() -> void:
	var now := battle.clock.now
	if style == Style.PASSIVE or now < _next: return
	var boss := battle.boss
	if style == Style.RUSH:
		_next = INF
		return commander.order_attack(battle.regiments, boss.default_part())
	_next = now + (2.0 if style == Style.SLOW else 0.4) # nobody reacts faster
	if style in [Style.STEADY, Style.SLOW] and not _formed: _form_up()
	_command()
	var marks := boss.danger()
	for r in battle.regiments:
		if not r.obeys(): continue
		var danger: StrikeArea = null
		for m in marks: if danger == null and m.reaches(r.middle, r.spread * 0.6): danger = m
		if danger:
			if _away.has(r) or danger.shape == BossAttackDef.Shape.CIRCLE and r.is_braced() and r.form.all_round and r.spirit.leadership > 45.0: continue # the square holds
			_away[r] = true
			var near := danger.a if danger.a == danger.b else Geometry2D.get_closest_point_to_segment(r.middle, danger.a, danger.b)
			var way := r.middle - near
			if way.length() < 1.0: way = (danger.b - danger.a).orthogonal() if danger.a != danger.b else r.middle - boss.flat + Vector2(0.1, 0)
			var goal := near + way.normalized() * (danger.radius + r.spread + 2.0)
			commander.order_point([r] as Array[Regiment], goal)
		elif marks.is_empty(): _away.erase(r)
	var free: Array[Regiment] = battle.regiments.filter(func(r: Regiment) -> bool: return r.obeys() and not _away.has(r))
	var core := boss.part(&"CORE")
	var shell := boss.guard_of(core)
	var feet := boss.part(&"FEET")
	if feet == null: feet = boss.part(&"LEGS")
	if feet == null: feet = shell
	var weights := boss.part(&"WEIGHTS")
	if boss.def.marches: return _stop_the_march(free)
	for r in free:
		if r.spirit.leadership < 32.0 or r.spirit.stamina < 18.0: _rests[r] = true
		elif r.spirit.leadership > 55.0 and r.spirit.stamina > 60.0: _rests.erase(r)
		if r.def.aura_radius > 0.0:
			_hold_off(r, 21.0, 26.0)
			continue
		if _rests.has(r) and not r.def.is_ranged() and not boss.is_down():
			_hold_off(r, 34.0, 44.0)
			continue
		var want: BossPart
		if r.def.is_ranged(): want = core if core.is_open() else shell
		elif boss.is_down() or core.is_open() and core.is_reachable(): want = core if core.is_open() else shell
		elif r.def.role == RegimentDef.Role.SPEAR: want = feet if feet and not feet.is_broken() else weights if weights and not weights.is_broken() else null
		elif shell and shell.is_reachable(): want = shell
		if want and boss.def.flies and not r.def.is_ranged() and not want.is_reachable(): want = null # nothing to hit up there
		if want == null: # swords wait out of reach for the next time it goes down
			_hold_off(r, 14.0, 30.0)
		elif r.target != want or r.order != Regiment.Order.ATTACK: commander.order_attack([r] as Array[Regiment], want)


## The commands of whoever leads, chosen by what they do: bring back who runs, protect when a blow is about to land on many,
## and hurt or hold the giant when it counts.
func _command() -> void:
	var boss := battle.boss
	var resolve := battle.powers.resolve
	var core := boss.part(&"CORE")
	var lands_soon := boss.state == Boss.State.WINDUP and boss.progress() > 0.5
	var tired := _some([RegimentDef.Role.SPEAR, RegimentDef.Role.INFANTRY, RegimentDef.Role.CAVALRY]).filter(func(r: Regiment) -> bool: return r.spirit.stamina < 30.0)
	for p in battle.powers.known:
		var near := battle.powers.touched(p, tired)
		var in_danger := near.filter(func(r: Regiment) -> bool: return boss.marks().any(func(m: StrikeArea) -> bool: return m.depth(r.middle) > 0.0)).size()
		var now := false
		if p.rallies: now = near.any(func(r: Regiment) -> bool: return not r.obeys()) or near.filter(func(r: Regiment) -> bool: return r.spirit.leadership < 42.0).size() >= 2
		elif p.harm < 1.0: now = lands_soon and in_danger >= 2
		elif p.stamina > 0.0: now = near.size() >= 2 and not boss.is_down()
		elif p.revives > 0.0: now = near.filter(func(r: Regiment) -> bool: return r.count() < r.def.unit_count * 0.7).size() >= 2
		elif p.reloads: now = boss.is_down() and resolve > 70.0
		elif p.speed > 1.0: now = boss.state == Boss.State.WINDUP and boss.progress() < 0.4 and in_danger >= 2 or boss.is_down() and resolve > 80.0
		elif p.charge > 1.0: now = boss.is_down() and core.is_open()
		elif p.holds: now = boss.def.flies and not boss.is_low() or boss.def.marches and not boss.is_pinned or resolve > 90.0
		elif p.blinds: now = _some([RegimentDef.Role.SPEAR, RegimentDef.Role.INFANTRY, RegimentDef.Role.CAVALRY]).filter(func(r: Regiment) -> bool: return r.spirit.leadership < 45.0).size() >= 2 or resolve > 95.0
		elif p.slows < 1.0: now = boss.is_down() or lands_soon and resolve > 80.0
		elif p.exposes > 1.0: now = boss.is_down() or core.is_open() and resolve > 60.0
		elif p.strikes > 0.0: now = resolve > p.cost + 15.0
		if now and battle.powers.use(p, near): return


## Squares stand in its way, everybody else who fights by hand goes around it, and machines aim at what they can hurt from there.
func _stop_the_march(free: Array[Regiment]) -> void:
	var boss := battle.boss
	var core := boss.part(&"CORE")
	var skids := boss.part(&"SKIDS")
	var face := boss.part(&"FACE")
	var walls := 0
	for r in free:
		var one: Array[Regiment] = [r]
		if r.def.aura_radius > 0.0:
			_hold_off(r, 21.0, 30.0)
			continue
		if r.def.role == RegimentDef.Role.SPEAR:
			walls += 1
			var ahead := (r.placement.middle - boss.flat).dot(boss.forward())
			if walls == 1 and r.order != Regiment.Order.ATTACK and ahead > 6.0 and ahead < 34.0 and absf((r.placement.middle - boss.flat).dot(boss.forward().orthogonal())) < 14.0: continue
			if walls == 1:
				commander.order_point(one, boss.flat + boss.forward() * 26.0)
				continue
		var want := core
		if r.def.is_ranged() and core.side(r.middle, r.def.arc_type == RegimentDef.Arc.HIGH_ARC) < 0.5: want = skids if not skids.is_broken() else face if not face.is_broken() else core
		if r.target != want or r.order != Regiment.Order.ATTACK: commander.order_attack(one, want)


func _form_up() -> void:
	_formed = true
	commander.order_formation(_some([RegimentDef.Role.SPEAR]), &"square")
	commander.order_formation(_some([RegimentDef.Role.INFANTRY, RegimentDef.Role.CAVALRY]), &"wedge")
	commander.order_formation(_some([RegimentDef.Role.SKIRMISHER, RegimentDef.Role.DIRECT_ARTILLERY, RegimentDef.Role.ARC_ARTILLERY]), &"firing_line")


## Stand between these distances from the boss, on the side where it is already.
func _hold_off(r: Regiment, near: float, far: float) -> void:
	var gap := r.placement.middle.distance_to(battle.boss.flat)
	if r.order != Regiment.Order.ATTACK and gap >= near and gap <= far: return
	commander.order_point([r] as Array[Regiment], battle.boss.flat + (r.middle - battle.boss.flat).normalized() * (minf(near, far) + far) * 0.5)


## Plays until somebody wins. Returns the seconds it took.
func play(limit := 420.0, step := 1.0 / 30.0) -> float:
	battle.begin()
	while not battle.over and battle.clock.now < limit:
		think()
		battle.tick(step)
	return battle.clock.now


## One level of a run: choose a way, fight, take the rewards. Prefers normal fights, a camp when the army is worn, and new regiments.
static func climb(tree: SceneTree, run: RunState, s: Style) -> String:
	var ways := run.routes()
	var way := ways[0]
	if run.strength() < 0.7: for w in ways: if w.kind == RunState.Kind.CAMP: way = w
	if run.strength() > 0.9 and ways.size() > 1 and ways[1].kind == RunState.Kind.ELITE: way = ways[1]
	if way.kind == RunState.Kind.CAMP:
		run.camp()
		return "Camp"
	var battle_: Battle = load("res://battle/battle.tscn").instantiate()
	battle_.def = run.battle_def(way)
	tree.root.add_child(battle_)
	battle_.set_process(false)
	var before := run.men()
	var seconds := Captain.new(battle_, s).play()
	run.after_battle(battle_, way)
	battle_.free()
	var took: Array[String] = []
	while run.stage == RunState.Stage.REWARD:
		var offers := run.rewards()
		var best := offers[0]
		if run.strength() < 0.6: for o in offers: if o.boon == null and o.recruit == null: best = o
		took.append(best.title())
		run.take(best)
	return "%s %.0fs %d>%d%s" % [way.title(), seconds, before, run.men(), " +" + ", ".join(took) if took else ""]
