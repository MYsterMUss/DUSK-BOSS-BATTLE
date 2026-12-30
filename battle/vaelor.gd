class_name Vaelor
extends RefCounted

const HERO: HeroDef = preload("res://data/heroes/vaelor.tres")
const RADIUS := 20.0
const STATION := Vector2(0, 27)
var focus := 100.0
var ready_at := PackedFloat64Array([0, 0, 0, 0])
var dome := Vector2.ZERO
var dome_until := 0.0
var mark: BossPart
var mark_until := 0.0
var posture := 0.0
var feather := false
var hinge := false
var hardened := false
var intel := false
var relics := 0


func cast(slot: int, b: Battle, at: Vector2, part: BossPart) -> bool:
	if not b.fighting() or slot < 0 or slot >= HERO.abilities.size(): return false
	var skill := HERO.abilities[slot]
	var now := b.clock.now
	if now < ready_at[slot] or focus < skill.focus:
		b.said.emit("Waiting for Focus or cooldown.")
		return false
	match slot:
		0:
			if not part or not part.is_open():
				b.said.emit("Aim at an exposed part.")
				return false
			mark = part
			mark_until = now + 10.0
		1:
			dome = b.field.inside(at)
			dome_until = now + 6.0
		2:
			if not b.boss.is_down():
				b.said.emit("Use Anchor while the titan is down.")
				return false
			b.boss.state_time -= 2.5
			for r in b.regiments:
				if r.middle.distance_to(at) <= RADIUS: r.fatigue = maxf(0, r.fatigue - 33.34)
		3:
			if not part or not part.is_open() or part.def.kind not in [BossPartDef.Kind.ARMOR_SHELL, BossPartDef.Kind.SHIELD_EMITTER] or part.share() >= 0.4:
				b.said.emit("Aim at an exposed plate below 40% health.")
				return false
			b.effects.lamp(part.heart(0), 32, 0.7)
			part.hurt(part.def.hp, 1.0)
	focus -= skill.focus
	ready_at[slot] = now + skill.cooldown
	b.said.emit(skill.title)
	return true


func reflect(b: Battle, amount: float) -> void:
	if not b.fighting() or b.boss.is_down(): return
	posture += amount
	if posture >= 100:
		b.boss.stagger()
		if b.boss.is_down(): b.said.emit("Posture broken! Strike now.")
