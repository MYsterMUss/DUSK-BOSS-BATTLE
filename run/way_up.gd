class_name WayUp
extends Control
## The whole screen behind the climb: sky, mountain, clouds, and on it the levels, the army on its march and the ways to choose from.

signal chosen(way: int)
signal pointed(way: int)

const MARCH_SECONDS := 2.2
const PALE := Color(1.0, 0.95, 0.82)
const EMBER := Color(1.0, 0.72, 0.30)
const ROSE := Color(1.0, 0.36, 0.66)
const INK := Color(0.075, 0.055, 0.125)
const FLAG := Color(0.37, 0.90, 0.88)

@onready var sky: ColorRect = $Sky
@onready var stage: Control = $Stage
@onready var front: ColorRect = $Front

var levels := 6
var level := 0
var won := false
## Glyphs of the ways on this level, and which of them the pointer is on.
var ways: Array[StringName] = []
var hot := -1
## The colour of whoever leads.
var flag := FLAG
## What was fought on the levels below.
var beaten: Array[StringName] = []

var _marched := 1.0
var _shown := -1
var _clock := 0.0


func _ready() -> void:
	stage.draw.connect(_paint)
	stage.gui_input.connect(_on_input)
	stage.mouse_exited.connect(func() -> void: _point(-1))
	resized.connect(_fit)
	_fit()


## How many screen pixels one pixel of the painting has. All of the mountain fits into every window: in a wide one
## there is more sky and more cloud on the right, in a tall one more sky above.
func _scale() -> float:
	return maxf(0.1, minf(size.x / Painting.SIZE.x, size.y / Painting.SIZE.y))


func to_screen(p: Vector2) -> Vector2:
	return p * _scale() + Vector2(0, size.y - Painting.SIZE.y * _scale())


func _fit() -> void:
	for c: Control in [sky, stage, front]:
		c.position = Vector2.ZERO
		c.size = size
	for c: ColorRect in [sky, front]:
		(c.material as ShaderMaterial).set_shader_parameter("size", size / _scale())
		(c.material as ShaderMaterial).set_shader_parameter("above", size.y / _scale() - Painting.SIZE.y)


func show_level(now: int, all: int, offers: Array[StringName], before: Array[StringName], is_won := false) -> void:
	if now != _shown: _marched = 0.0 if now == _shown + 1 and _shown >= 0 else 1.0
	_shown = now
	level = now
	levels = all
	ways = offers
	beaten = before
	won = is_won
	hot = -1
	(sky.material as ShaderMaterial).set_shader_parameter("beam", 0.0 if won else 1.0)


func _process(delta: float) -> void:
	_clock += delta
	_marched = minf(1.0, _marched + delta / MARCH_SECONDS)
	stage.queue_redraw()


## Where the sign of one way hangs, in pixels of the painting.
func _sign_at(way: int) -> Vector2:
	var at := Painting.stop(level, levels)
	if level == levels - 1: return at + Vector2(0, -36)
	return at + Vector2((way - (ways.size() - 1) * 0.5) * 23.0, -27.0 - (3.0 if ways.size() == 3 and way == 1 else 0.0))


func _way_under(p: Vector2) -> int:
	var at := (p - to_screen(Vector2.ZERO)) / _scale()
	for k in ways.size(): if Rect2(_sign_at(k) - Vector2(11, 10), Vector2(22, 21)).has_point(at): return k
	return -1


func _on_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion: _point(_way_under(event.position))
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var way := _way_under(event.position)
		if way >= 0: chosen.emit(way)


func _point(way: int) -> void:
	if way == hot: return
	hot = way
	pointed.emit(way)


# ---- painting, in the big pixels ----

func _box(x: float, y: float, w: float, h: float, c: Color) -> void:
	stage.draw_rect(Rect2(floorf(x), floorf(y), w, h), c)


func _paint() -> void:
	stage.draw_set_transform(to_screen(Vector2.ZERO), 0.0, Vector2.ONE * _scale())
	stage.draw_texture(Painting.picture(levels), Vector2.ZERO)
	_giant()
	for n in levels - 1: _level(n)
	var here := mini(level, levels - 1)
	if _marched < 1.0 and here > 0: _march(Painting.trail(here - 1, levels), smoothstep(0.0, 1.0, _marched) * (0.93 if here == levels - 1 else 1.0))
	elif here == levels - 1: _march(Painting.trail(here - 1, levels), 0.93) # nobody goes up to the giant before the fight
	else: _army(Painting.stop(here, levels) + Vector2(-9, 0))
	if _marched >= 1.0: for k in ways.size(): _sign(k)


## The final boss, seen from below: small, black against the sky, and awake.
func _giant() -> void:
	var at := Painting.SUMMIT
	if won: # a heap of stones
		for s: Array in [[-14, -3, 9, 5], [-4, -5, 8, 7], [5, -2, 10, 4], [-9, 0, 20, 2]]: _box(at.x + s[0], at.y + s[1], s[2], s[3], INK)
		return
	var sway := roundf(sin(_clock * 0.7) * 0.6)
	const LIT := Color(0.46, 0.30, 0.42)
	for s: Array in [[-11, -17, 5, 18], [6, -17, 5, 18], [-14 + sway, -24, 28, 7], [-9 + sway, -27, 18, 3], [-6 + sway, -30, 2, 3], [-1 + sway, -31, 3, 4], [5 + sway, -30, 2, 3], [-17 + sway, -21, 3, 13], [14 + sway, -21, 3, 13]]: _box(at.x + s[0], at.y + s[1], s[2], s[3], INK)
	for s: Array in [[10, -17, 1, 17], [-7, -17, 1, 17], [13 + sway, -24, 1, 7], [16 + sway, -20, 1, 11]]: _box(at.x + s[0], at.y + s[1], s[2], s[3], LIT)
	var glow := 0.75 + 0.25 * sin(_clock * 2.2)
	_box(at.x - 3 + sway, at.y - 16, 6, 7, ROSE * Color(glow, glow, glow))
	_box(at.x - 1 + sway, at.y - 15, 3, 4, Color(1.0, 0.82, 0.92))


func _level(n: int) -> void:
	var at := Painting.stop(n, levels)
	var done := n < level or won
	if done or n == level: # torches burn where the army has been
		for side: int in [-1, 1]:
			var x := at.x + side * 19
			var f := int(_clock * 9.0 + n * 3 + side) % 3
			_box(x, at.y - 10 - f % 2, 1, 3, Color(1.0, 0.86, 0.45))
			_box(x - 1 + f % 2, at.y - 9, 2, 2, EMBER)
			_box(x - 1, at.y - 8, 3, 1, Color(0.95, 0.42, 0.20))
	if done and n < beaten.size() and beaten[n] != &"":
		if beaten[n] == &"camp": stage.draw_texture(Glyphs.of(&"camp"), (at + Vector2(-2, -11)).floor(), Color(0.8, 0.75, 0.8))
		else: # what is left of the foe, and a flag in it
			for s: Array in [[-6, -3, 6, 3], [1, -4, 5, 4], [6, -2, 4, 2], [-9, -1, 4, 1]]: _box(at.x + s[0], at.y + s[1], s[2], s[3], Color(0.24, 0.20, 0.28))
			for s: Array in [[-1, -4, 2, 1], [4, -4, 2, 1]]: _box(at.x + s[0], at.y + s[1], s[2], s[3], Color(0.52, 0.46, 0.54))
			_box(at.x - 2, at.y - 14, 1, 12, INK)
			_box(at.x - 1, at.y - 14, 6 + int(_clock * 3.0 + n) % 2, 4, EMBER)


func _march(way: PackedVector2Array, t: float) -> void:
	for k in 7:
		var i := int(t * (way.size() - 1)) - k * 3
		if i >= 0: _man(way[i], k)


func _army(at: Vector2) -> void:
	for k in 7: _man(at - Vector2(k * 2.6 - 6.0, 0), k)


func _man(at: Vector2, k: int) -> void:
	const CLOTH: Array[Color] = [Color(0.37, 0.90, 0.88), Color(0.81, 0.42, 0.10), Color(0.47, 0.28, 0.71), Color(0.76, 0.71, 0.64), Color(0.81, 0.42, 0.10), Color(0.14, 0.53, 0.47), Color(0.71, 0.18, 0.17)]
	var up := float(int(_clock * 7.0 + k) % 2) if _marched < 1.0 else 0.0
	_box(at.x, at.y - 3 - up, 2, 3, INK)
	_box(at.x, at.y - 5 - up, 2, 2, flag if k == 0 else CLOTH[k])
	_box(at.x, at.y - 6 - up, 2, 1, Color(0.90, 0.72, 0.58))
	if k == 0: # the standard goes first
		_box(at.x + 2, at.y - 13 - up, 1, 13, INK)
		_box(at.x + 3, at.y - 13 - up, 6, 4, flag)


func _sign(k: int) -> void:
	var lift := sin(_clock * 2.0 + k * 1.3) * 0.8 - (2.0 if k == hot else 0.0)
	var at := (_sign_at(k) + Vector2(0, lift)).floor()
	var edge := PALE if k == hot else ROSE if level == levels - 1 else EMBER
	if level < levels - 1: for y in range(int(at.y) + 9, int(Painting.stop(level, levels).y) - 7, 3): _box(at.x, y, 1, 1, edge)
	else: return _crown(at, edge)
	_box(at.x - 11, at.y - 9, 22, 19, INK)
	_box(at.x - 10, at.y - 8, 20, 17, edge)
	_box(at.x - 9, at.y - 7, 18, 15, Color(0.20, 0.14, 0.27) if k == hot else Color(0.13, 0.095, 0.19))
	stage.draw_texture(Glyphs.of(ways[k]), at + Vector2(-7, -6))


## On the summit nothing needs a sign: only marks above the giant.
func _crown(at: Vector2, c: Color) -> void:
	for s: Array in [[-4, 0, 9, 1], [-3, 1, 7, 1], [-2, 2, 5, 1], [-1, 3, 3, 1], [0, 4, 1, 1]]: _box(at.x + s[0], at.y + s[1] + 1, s[2], s[3], c)
