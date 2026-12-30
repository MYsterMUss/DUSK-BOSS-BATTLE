class_name BattleClock
extends Node
## The time of the battle. Tactical pause, half and double speed all go through here.
## Engine.time_scale carries it to everything that moves. Camera, orders and signs use real time, so they work while paused.

signal changed

const SPEEDS: Array[float] = [0.5, 1.0, 2.0]

var now := 0.0
var speed := 1.0
var paused := true: set = set_paused


func set_paused(on: bool) -> void:
	paused = on
	_apply()


func set_speed(value: float) -> void:
	speed = value
	paused = false


func next_speed() -> void:
	set_speed(SPEEDS[(SPEEDS.find(speed) + 1) % SPEEDS.size()])


func advance(dt: float) -> void:
	now += dt
	RenderingServer.global_shader_parameter_set(&"battle_time", now)


func _apply() -> void:
	if is_inside_tree(): Engine.time_scale = 0.0 if paused else speed
	changed.emit()


func _enter_tree() -> void:
	RenderingServer.global_shader_parameter_set(&"battle_time", now)
	_apply()


func _exit_tree() -> void:
	Engine.time_scale = 1.0
