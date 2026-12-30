class_name CameraRig
extends Node3D
## Looks at a point on the ground. Zooming in also lowers the camera, from a tactical view to a low one between the ranks.
## Uses real time, so it moves during a pause.

@export var battle: Battle

const NEAR := 48.0
const FAR := 250.0
const LOW := 0.42 ## angle to the ground, near
const HIGH := 0.94 ## and far
const EDGE := 6.0 ## pixels at the border of the window that push the view

@onready var camera: Camera3D = $Camera

## 0 is close and low, 1 is far and steep.
var zoom := 0.84
var focus := Vector2(0, -15)
var yaw := -0.30

var _zoom := 0.84
var _focus := Vector2(0, -15)
var _yaw := -0.30
var _last := 0


func _ready() -> void:
	# Frame the encounter above the regiment cards, including the rear artillery.
	zoom = 0.97
	focus.y = -11.0
	yaw = -0.15
	if battle.def.boss.id == &"orrery":
		zoom = 1.0
		focus.y = -17.0
		yaw = -0.05
	_last = Time.get_ticks_usec()
	get_viewport().size_changed.connect(_fit)
	_fit()
	look(0.0)


## The world is drawn with few pixels, each a whole number of screen pixels wide. The signs on top stay sharp.
func _fit() -> void:
	var window := get_window()
	window.scaling_3d_mode = Viewport.SCALING_3D_MODE_NEAREST
	window.scaling_3d_scale = 1.0 / maxf(1.0, roundf(window.size.y / 360.0))


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	var dt := minf((now - _last) / 1e6, 0.1)
	_last = now
	var push := Input.get_vector(&"camera_left", &"camera_right", &"camera_up", &"camera_down")
	var window := get_window()
	if window.has_focus() and window.mode != Window.MODE_MINIMIZED:
		var at := window.get_mouse_position()
		var size := window.get_visible_rect().size
		if Rect2(Vector2.ZERO, size).has_point(at):
			push.x += float(at.x > size.x - EDGE) - float(at.x < EDGE)
			push.y += float(at.y > size.y - EDGE) - float(at.y < EDGE)
	slide(push.limit_length() * dt * lerpf(26.0, 90.0, zoom))
	yaw += Input.get_axis(&"camera_turn_left", &"camera_turn_right") * dt * 1.5
	look(1.0 - exp(-dt * 10.0))


## Moves the view. x is to the right of the screen, y is towards the player.
func slide(step: Vector2) -> void:
	focus = (focus + step.rotated(-yaw)).clamp(Vector2(-85, -75), Vector2(85, 85))


func zoom_by(step: float) -> void:
	zoom = clampf(zoom + step, 0.0, 1.0)


func look(ease_: float) -> void:
	if ease_ == 0.0: ease_ = 1.0
	_zoom = lerpf(_zoom, zoom, ease_)
	_focus = _focus.lerp(focus, ease_)
	_yaw = lerpf(_yaw, yaw, ease_)
	camera.fov = 24.0 + 6.0 * smoothstep(0.78, 1.0, _zoom)
	var far := NEAR * pow(FAR / NEAR, _zoom)
	var pitch := lerpf(LOW, HIGH, _zoom)
	var out := Vector3(sin(_yaw) * cos(pitch), sin(pitch), cos(_yaw) * cos(pitch))
	var at := Vector3(_focus.x, lerpf(5.0, 0.0, _zoom), _focus.y)
	var t := battle.clock.now * 38.0 if battle and battle.clock else 0.0
	var shake := battle.effects.shake * 0.7 if battle and battle.effects else 0.0
	at += Vector3(sin(t * 1.1), sin(t * 1.7 + 1.0), sin(t * 1.3 + 2.0)) * shake
	camera.look_at_from_position(at + out * far, at, Vector3.UP)
	RenderingServer.global_shader_parameter_set(&"card_stretch", minf(1.0 / cos(pitch), 1.9))


func meet_ground(screen: Vector2) -> Vector2:
	return battle.field.meet(camera.project_ray_origin(screen), camera.project_ray_normal(screen))
