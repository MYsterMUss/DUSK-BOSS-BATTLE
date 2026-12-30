extends Boss
## Phase gates are the two independent anchors. Posture cannot skip the crash.
var crashed := false
var wind_until := 0.0
var _crash: BossAttackDef


func setup(d: BossDef, b: Battle, at: Vector2) -> void:
	super.setup(d, b, at)
	for a in def.attacks:
		if a.id == &"crash": _crash = a


func guard_of(p: BossPart) -> BossPart:
	if p.def.vital and not crashed:
		for key in [&"PORT", &"STARBOARD"]:
			if not part(key).is_broken(): return part(key)
	return null


func exposed(p: BossPart) -> bool:
	return crashed or not p.def.vital


func _on_part_broke(p: BossPart) -> void:
	super._on_part_broke(p)
	if p.def.id == &"GYROS": wind_until = 0.0
	if p.def.id not in [&"PORT", &"STARBOARD"]: return
	phase += 1
	if phase == 2:
		battle.said.emit("One anchor left! Break the rings to stop downdrafts.")
	else:
		_warn(_crash, StrikeArea.circle(flat, _crash.radius))


func _available(a: BossAttackDef) -> bool:
	return a != _crash and super._available(a)


func _advance(dt: float) -> void:
	_decide -= dt
	if state_time >= 0.7 and _decide <= 0:
		_decide = 0.35
		if _choose(): return
	var t := battle.clock.now
	var goal := Vector2(16 * sin(t * 0.14), -9 + 9 * sin(t * 0.24))
	flat = flat.move_toward(goal, def.walk_speed * dt)
	var nearest := battle.nearest_regiment(flat)
	if nearest: _turn_to(nearest.middle, dt)


func _impact() -> void:
	if attack.id == &"gust": wind_until = battle.clock.now + 5.0
	super._impact()
	if attack == _crash:
		battle.field.crater(flat, attack.radius)
		crashed = true
		stagger()
		battle.said.emit("Grounded for six seconds! Charge Zenith!")


func stagger() -> void:
	if crashed:
		super.stagger()
	elif battle.hero:
		battle.hero.posture = 0
		if phase < 3 and state == State.WINDUP:
			area = null
			_go(State.RECOVER)
			battle.said.emit("Flight disrupted! Focus the wing anchors.")


func hit_scale(target: BossPart, origin: Vector2, _lobbed: bool, missile: bool) -> float:
	if is_down() or not missile: return 1.0
	var factor := 1.0
	if target != part(&"GYROS") and not part(&"GYROS").is_broken(): factor = 0.7
	if battle.clock.now < wind_until and not (battle.hero and battle.hero.feather):
		if battle.field.height(origin) <= battle.field.height(flat): factor *= 0.5
	return factor


func phase_label() -> String:
	if not crashed and phase == 3: return "Falling"
	if battle.clock.now < wind_until: return "Gust %.1fs" % (wind_until - battle.clock.now)
	return super.phase_label()
