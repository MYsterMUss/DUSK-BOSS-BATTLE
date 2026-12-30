extends BossRig
## Floating stone guards. Their headpieces identify their attacks from above.

func build(unit: BossPart, kind: String) -> void:
	var body := block(unit, Vector3.ZERO, Vector3(5,5,4))
	body.carved = true
	block(unit, Vector3(0,1.5,1.8), Vector3(3.6,3.6,3.6), Ramp.GOLD, Vector3(32,0,45))
	block(unit, Vector3(0,2.2,2.7), Vector3(2.7,2.7,2.7), Ramp.FLESH, Vector3(32,0,45))
	block(unit, Vector3(0,-2,0), Vector3(3.8,2,3.8), Ramp.GOLD, Vector3(0,45,0))
	for s in [-1,1]:
		var x := float(s)
		block(unit, Vector3(3.2*x,0,0), Vector3(1.5,5,4), Ramp.STONE, Vector3(0,0,-x*13))
		match kind:
			"Mortar":
				block(unit, Vector3(3*x,3,-1), Vector3(2.6,4,2.6), Ramp.GOLD, Vector3(15,0,0))
				block(unit, Vector3(3*x,5,-0.5), Vector3(1.7,0.6,1.7), Ramp.STONE, Vector3(15,0,0))
			"Lancer":
				for j in 3:
					block(unit, Vector3((4.8+j*1.4)*x,1+j*0.8,-j), Vector3(1.3,2.2,6-j), Ramp.GOLD if j == 1 else Ramp.STONE, Vector3(27,0,0))
			"Crusher":
				block(unit, Vector3(5.5*x,-1,1), Vector3(4.2,4.6,5.4), Ramp.STONE)
				block(unit, Vector3(5.5*x,1.4,1), Vector3(4.5,0.9,5.6), Ramp.GOLD)
			"Oracle":
				for j in 4:
					var angle := (j+0.5)*PI/4
					block(unit, Vector3(6*x*sin(angle),3*cos(angle),-5*cos(angle)), Vector3(1.6,1.4,4.5), Ramp.GOLD, Vector3(0,90+x*rad_to_deg(angle),0))


func pose(_dt: float) -> void:
	var t := boss.battle.clock.now
	for i in boss.parts.size():
		var unit := boss.parts[i]
		if unit.is_broken(): continue
		var flank := i - (boss.parts.size()-1)*0.5
		var spread := 20.0 if boss.parts.size() == 4 else 24.0
		var offset := Vector2(flank * spread + 2*sin(0.6*t+i), 5*sin(0.55*t+2*i))
		var active := boss.attack and boss.attack.needs_part == unit.def.id and boss.state == Boss.State.WINDUP
		var lift := 2.5 * boss.progress() if active else 0.0
		if boss.is_down(): lift = -2.0
		unit.global_position = boss.battle.field.on_ground(boss.flat + offset, 5 + sin(2*t+i) * 0.6 + lift)
		unit.rotation = Vector3(0.14*sin(t+i),-flank*0.16,0.1*cos(1.7*t+i))
	salvo(emitter(), 3)


func emitter() -> Vector3:
	if not boss.attack: return super.emitter()
	return boss.part(boss.attack.needs_part).global_position + Vector3.UP * 2
