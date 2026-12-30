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
	if not battle.enemies.is_empty(): return _fight_army()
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


# ---- against an army ----

const BEHIND := 10.0 ## bows and the hero stand this far behind the front
const SIGHT := 60.0
const PATIENCE := 10.0 ## seconds without an enemy in sight before the line goes on
const STEP := 15.0

## Where the front stands (south is positive), the place of each regiment beside its middle, and since when nobody was in sight.
var _front := INF
var _posts: Dictionary[Regiment, Vector2] = {}
var _alone_since := 0.0


## One line of spears with swords at its ends, bows and the hero behind it. The line lets the enemy come. Swords and riders go for
## the side of whoever is busy with it.
func _fight_army() -> void:
	var now := battle.clock.now
	var foes := battle.enemies.filter(func(r: Regiment) -> bool: return r.obeys())
	if style == Style.RUSH:
		_next = INF
		for r in battle.regiments: commander.order_attack([r] as Array[Regiment], battle.nearest_foe(r))
		return
	_next = now + (2.0 if style == Style.SLOW else 0.4)
	if foes.is_empty(): return
	if _posts.is_empty(): _take_posts()
	_command_army(foes)
	var only_bows := foes.all(func(f: Regiment) -> bool: return f.def.is_ranged())
	if battle.regiments.any(func(r: Regiment) -> bool: return r.obeys() and foes.any(func(f: Regiment) -> bool: return f.middle.distance_to(r.middle) < SIGHT)): _alone_since = now
	elif now - _alone_since > PATIENCE:
		_alone_since = now
		_front -= STEP
	for r in battle.regiments:
		if not r.obeys(): continue
		if r.spirit.leadership < 32.0: _rests[r] = true
		elif r.spirit.leadership > 55.0: _rests.erase(r)
		var by_hand := not r.def.is_ranged() and r.def.aura_radius <= 0.0
		if by_hand and _in_melee(r) and r.def.role == RegimentDef.Role.SPEAR: continue
		if _rests.has(r) and not _in_melee(r):
			_stand(r, Vector2(0, _front + BEHIND * 1.5))
			continue
		var prey := _prey(r, foes, only_bows) if by_hand else null
		if prey == null: _stand(r, Vector2(0, _front) + _posts[r])
		elif r.target != prey or r.order != Regiment.Order.ATTACK: commander.order_attack([r] as Array[Regiment], prey)


func _in_melee(r: Regiment) -> bool:
	return r.is_fighting() or r.is_struck()


## Whom swords and riders go for, or null: then they keep their place. Spears leave the line only when nothing but bows is left.
func _prey(r: Regiment, foes: Array, only_bows: bool) -> Regiment:
	if r.order == Regiment.Order.ATTACK and r.target is Regiment and r.target.is_open(): return r.target # one thing after the other
	var among := foes.filter(_in_melee)
	if only_bows: among = foes
	elif r.def.role == RegimentDef.Role.SPEAR: return null
	elif r.def.role == RegimentDef.Role.CAVALRY:
		var bows := foes.filter(func(f: Regiment) -> bool: return f.def.is_ranged() and not foes.any(func(g: Regiment) -> bool: return not g.def.is_ranged() and g.middle.distance_to(f.middle) < 20.0))
		if not bows.is_empty(): among = bows
	var best: Regiment = null
	for f: Regiment in among: if best == null or f.middle.distance_to(r.middle) < best.middle.distance_to(r.middle): best = f
	return best


func _stand(r: Regiment, at: Vector2) -> void:
	if r.order == Regiment.Order.ATTACK or r.placement.middle.distance_to(at) > 3.0: commander.order_point([r] as Array[Regiment], at)


## Gives everybody his place once: spears in the middle of the front, swords beside them, riders outside. The hero stands between the bows, ballistas on the wings.
func _take_posts() -> void:
	if style != Style.LINES:
		commander.order_formation(_some([RegimentDef.Role.SPEAR]), &"shieldwall")
		commander.order_formation(_some([RegimentDef.Role.INFANTRY, RegimentDef.Role.CAVALRY]), &"wedge")
		commander.order_formation(_some([RegimentDef.Role.SKIRMISHER]), &"firing_line")
	var rows: Array[Array] = [
		_some([RegimentDef.Role.SPEAR]) + _some([RegimentDef.Role.INFANTRY]) + _some([RegimentDef.Role.CAVALRY]),
		_some([RegimentDef.Role.COMMANDER]) + _some([RegimentDef.Role.SKIRMISHER]),
		_some([RegimentDef.Role.ARC_ARTILLERY])]
	var wing := 0.0
	for r: Regiment in rows[0]: _front = minf(_front, r.middle.y)
	if _front == INF: _front = 10.0
	for k in rows.size():
		var ends: Array[float] = [0.0, 0.0]
		for i in rows[k].size(): # from the middle to both ends
			var r: Regiment = rows[k][i]
			var wide := r.form.width(r.form.default_files(r.count())) + 2.5
			var way := i % 2
			if i == 0: ends = [wide * 0.5, wide * 0.5]
			else: ends[way] += wide
			_posts[r] = Vector2(0.0 if i == 0 else (ends[way] - wide * 0.5) * (1 if way else -1), k * BEHIND)
			wing = maxf(wing, ends[way])
	var flat := _some([RegimentDef.Role.DIRECT_ARTILLERY])
	for i in flat.size(): # ballistas shoot flat: outside, where none of ours stands before them
		var wide := flat[i].form.width(flat[i].form.default_files(flat[i].count())) + 2.5
		if i % 2 == 0: wing += wide
		_posts[flat[i]] = Vector2((wing - wide * 0.5) * (1 if i % 2 else -1), BEHIND * 0.5)


## As _command(), but "in melee" takes the place of "a blow is about to land".
func _command_army(foes: Array) -> void:
	var resolve := battle.powers.resolve
	var tired := _some([RegimentDef.Role.SPEAR, RegimentDef.Role.INFANTRY, RegimentDef.Role.CAVALRY]).filter(func(r: Regiment) -> bool: return r.spirit.stamina < 30.0)
	var busy := battle.regiments.filter(func(r: Regiment) -> bool: return r.obeys() and _in_melee(r)).size()
	for p in battle.powers.known:
		var near := battle.powers.touched(p, tired)
		var in_danger := near.filter(_in_melee).size()
		var now := false
		if p.reach == PowerDef.Reach.GIANT:
			if resolve < p.cost or busy < 3 and resolve <= 90.0: continue
			if p.strikes > 0.0:
				near = _aim_star(p, foes)
				if near.is_empty(): continue
			now = true
		elif p.rallies: now = near.any(func(r: Regiment) -> bool: return not r.obeys()) or near.filter(func(r: Regiment) -> bool: return r.spirit.leadership < 42.0).size() >= 2
		elif p.harm < 1.0: now = in_danger >= 2
		elif p.stamina > 0.0: now = near.size() >= 2
		elif p.revives > 0.0: now = near.filter(func(r: Regiment) -> bool: return r.count() < r.def.unit_count * 0.7).size() >= 2
		elif p.reloads: now = busy > 0 and resolve > 70.0
		elif p.charge > 1.0 or p.speed > 1.0: now = in_danger >= 2 and resolve > 60.0
		if now and battle.powers.use(p, near): return


## A star hurts friends, too: it needs an enemy that none of ours is near. One of ours who is not in melee points at it.
func _aim_star(p: PowerDef, foes: Array) -> Array[Regiment]:
	var from := battle.powers.bearer()
	var free := battle.regiments.filter(func(r: Regiment) -> bool: return r.obeys() and r != from and not _in_melee(r))
	if from == null or free.is_empty(): return []
	for f: Regiment in foes:
		if f.middle.distance_to(from.middle) >= p.distance: continue
		if battle.regiments.any(func(r: Regiment) -> bool: return r.is_alive() and not r.soldiers.around(f.middle, p.strike_radius + 4.0, battle.clock.now).is_empty()): continue
		var one: Array[Regiment] = [free[0]]
		commander.order_attack(one, f)
		return one
	return []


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
	if not battle.enemies.is_empty() and style not in [Style.PASSIVE, Style.RUSH]: # before the start everybody stands at once where he is put
		_take_posts()
		for r in battle.regiments: _stand(r, Vector2(0, _front) + _posts[r])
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
