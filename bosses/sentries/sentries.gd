extends Boss
## Each vital target is a separate enemy. Its signature attack dies with it.

func setup(d: BossDef, b: Battle, at: Vector2) -> void:
	for spec in d.parts:
		var soldier := BossPart.new()
		soldier.name = spec.id
		add_child(soldier)
		rig.call(&"build", soldier, spec.title)
	super.setup(d, b, at)


func _turn_to(_where: Vector2, _dt: float) -> float:
	# Keep the line facing the army. Each sentry faces its own target.
	return 0.0


func _advance(dt: float) -> void:
	_decide -= dt
	if _decide <= 0:
		_decide = 0.35
		if _choose(): return
	# Close the distance even if the player falls back.
	var goal := battle.nearest_regiment(flat)
	if goal and flat.distance_to(goal.middle) > def.keep_distance:
		flat = flat.move_toward(goal.middle, def.walk_speed * dt)


func _options(a: BossAttackDef) -> Array[StrikeArea]:
	if a.aim != BossAttackDef.Aim.SELF: return super._options(a)
	return [StrikeArea.circle(part(a.needs_part).foot(0), a.radius)]


func part_behind(_p: BossPart) -> BossPart:
	return default_part()
