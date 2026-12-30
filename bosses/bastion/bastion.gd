extends Boss
## The engine keeps its shield square to the Keep, even when targeting a flank.
const KEEP := Vector2(0, 60)
const CONTACT := 10.0
var pinned := false


func remaining() -> float:
	return maxf(flat.distance_to(KEEP) - CONTACT, 0.0)


func tick(dt: float) -> void:
	if battle.over and state != State.DEAD: return
	if is_fighting() and not is_down():
		var health := part(&"CORE").share()
		if remaining() <= 26 or health <= 0.33: phase = 3
		elif remaining() <= 66 or health <= 0.66: phase = 2
		pinned = false
		for r in battle.regiments:
			if not r.is_alive() or not r.braced or r.is_marching(): continue
			var gap := r.middle - flat
			if absf(gap.x) <= 13 and gap.y >= 0 and gap.y <= 13:
				pinned = true
				break
		var pace := def.walk_speed * (1.65 if phase == 3 else 1.0)
		if part(&"SKIDS").is_broken(): pace *= def.lame_speed
		if pinned: pace *= 0.25
		if state == State.WINDUP and attack.id == &"ram": pace = 0
		flat = flat.move_toward(KEEP, pace * dt)
		if remaining() <= 0.0:
			battle.said.emit("The Bastion breached the Keep!")
			battle._finish(false)
			return
	super.tick(dt)


func _advance(dt: float) -> void:
	_decide -= dt
	if _decide <= 0:
		_decide = 0.25
		_choose()


func _options(a: BossAttackDef) -> Array[StrikeArea]:
	if a.id != &"ram": return super._options(a)
	var from := flat + forward() * 3.0
	return [StrikeArea.lane(from, from + forward() * a.length, a.width)]


func hit_scale(target: BossPart, origin: Vector2, lobbed: bool, _missile: bool) -> float:
	if lobbed: return 1.0
	var facing := flat.direction_to(origin).dot(forward())
	if facing > 0.5 and not part(&"FACE").is_broken(): return 0.1
	if facing < -0.5 and target.def.vital: return 3.0
	return 1.0


func phase_label() -> String:
	return "%s %dm" % ["Pinned" if pinned else super.phase_label(), ceili(remaining())]


## A direct order from the road meets the shutter first. The player must
## actually move off the road to reach the kiln without breaking the wall.
func melee_target(requested: BossPart, from: Vector2) -> BossPart:
	if requested.def.vital and not part(&"FACE").is_broken() and flat.direction_to(from).dot(forward()) > 0.5:
		return part(&"FACE")
	return requested
