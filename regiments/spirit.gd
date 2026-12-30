class_name Spirit
extends RefCounted
## Courage and stamina of one regiment. Knows only its own numbers: the regiment tells it what happens around it.

enum Courage { STEADY, SHAKEN, WAVERING, ROUTING }
enum Fatigue { FRESH, ACTIVE, WINDED, TIRED, EXHAUSTED }

const COURAGE: Array[String] = ["Steady", "Shaken", "Wavering", "Routing"]
const FATIGUE: Array[String] = ["Fresh", "Active", "Winded", "Tired", "Exhausted"]

var rules: RulesDef
var leadership := 100.0
var stamina := 100.0
## Runs until it has rallied, even when leadership rises again on the way.
var routing := false

var _base := 100.0
var _drain := 1.0


func _init(r: RulesDef, base: float, drain: float) -> void:
	rules = r
	_base = base
	_drain = drain
	leadership = base


func courage() -> Courage:
	if routing: return Courage.ROUTING
	return _step(leadership, rules.courage_steps) as Courage


func fatigue() -> Fatigue:
	return _step(stamina, rules.fatigue_steps) as Fatigue


func attack() -> float:
	return rules.courage_attack[courage()]


func reload() -> float:
	return rules.courage_reload[courage()] * rules.fatigue_reload[fatigue()]


func speed() -> float:
	return rules.fatigue_speed[fatigue()] * (rules.run_speed if routing else 1.0)


func defense() -> float:
	return rules.fatigue_defense[fatigue()]


## Something frightening, or with a minus something that gives heart.
func shock(points: float) -> void:
	leadership = clampf(leadership - points, 0.0, 100.0)


## terror: points a second from the boss. alive: share of the regiment that still stands. calm: nobody fights it hand to hand.
func feel(dt: float, terror: float, near_commander: bool, alive: float, calm := true) -> void:
	var change := -terror * (rules.aura_terror if near_commander else 1.0)
	if near_commander: change += rules.aura_rally if routing else rules.aura_recover
	if terror <= 0.0 and calm: change += rules.recover_running if routing else rules.recover
	var ceiling := maxf(_base - (1.0 - alive) * rules.loss_memory, rules.rally_at + 1.0)
	if change <= 0.0: leadership = maxf(0.0, leadership + change * dt)
	elif leadership < ceiling: leadership = minf(ceiling, leadership + change * dt)


## march: 0 stands, 1 marches, more is running. climbed: units of height since the last call.
func tire(dt: float, march: float, fighting: bool, climbed: float) -> void:
	if march > 0.0 or fighting: stamina -= (rules.march_drain * march + rules.fight_drain * float(fighting)) * _drain * dt
	else: stamina += rules.rest * dt
	stamina = clampf(stamina - maxf(0.0, climbed) * rules.climb_drain * _drain, 0.0, 100.0)


## True in the moment it breaks.
func breaks() -> bool:
	if routing or leadership >= rules.courage_steps[2]: return false
	routing = true
	return true


## True in the moment it obeys again.
func rallies() -> bool:
	if not routing or leadership < rules.rally_at: return false
	routing = false
	return true


func _step(value: float, steps: PackedFloat32Array) -> int:
	for i in steps.size(): if value >= steps[i]: return i
	return steps.size()
