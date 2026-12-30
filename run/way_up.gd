class_name WayUp
extends Control
## The framed picture of the climb: a seal with a number on every level, what stands there, the army on its march,
## and next to the army the ways to choose from.

signal chosen(way: int)
signal pointed(way: int)

const UI := preload("res://ui/kit.gd")
const MARCH_SECONDS := 2.2
const FLAG := Color(0.37, 0.90, 0.88)
## Screen pixels for one pixel of the painting.
const BIG := 2.0
## Half the size of a seal and of a sign, and the room from one sign to the next, in pixels of the painting.
const SEAL := Vector2(10, 10)
const SIGN := Vector2(11, 10)
const STEP := 24.0

@onready var stage: Control = $Stage

var levels := 6
var level := 0
var won := false
## What each level is called.
var names: Array = []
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


func to_screen(p: Vector2) -> Vector2:
	return p * BIG


func show_level(now: int, all: int, offers: Array[StringName], before: Array[StringName], is_won := false) -> void:
	if now != _shown: _marched = 0.0 if now == _shown + 1 and _shown >= 0 else 1.0
	_shown = now
	level = now
	levels = all
	ways = offers
	beaten = before
	won = is_won
	hot = -1


func _process(delta: float) -> void:
	if not is_visible_in_tree(): return
	_clock += delta
	_marched = minf(1.0, _marched + delta / MARCH_SECONDS)
	stage.queue_redraw()


## Names and signs stand on the side of a level where the picture has more room: 1 is right, -1 is left.
func _side(n: int) -> float:
	return 1.0 if Painting.stop(n, levels).x < Painting.SIZE.x * 0.5 else -1.0


## The middle of the sign of one way, in pixels of the painting. The first way is always the one on the left.
func _sign_at(way: int) -> Vector2:
	var place := way if _side(level) > 0.0 else ways.size() - 1 - way
	return Painting.stop(level, levels) + Vector2(_side(level) * (STEP + place * STEP), 0)


func _way_under(p: Vector2) -> int:
	for k in ways.size(): if Rect2(_sign_at(k) - SIGN, SIGN * 2.0).has_point(p / BIG): return k
	return -1


func _on_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion: _point(_way_under(event.position))
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var way := _way_under(event.position)
		if way >= 0: chosen.emit(way)


func _point(way: int) -> void:
	if way == hot: return
	hot = way
	stage.mouse_default_cursor_shape = CURSOR_POINTING_HAND if way >= 0 else CURSOR_ARROW
	pointed.emit(way)


# ---- painting ----

func _paint() -> void:
	stage.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * BIG)
	stage.draw_texture(Painting.picture(), Vector2.ZERO)
	stage.draw_set_transform(Vector2.ZERO)
	for n in levels: _level(n)
	stage.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * BIG)
	var here := mini(level, levels - 1)
	if _marched < 1.0 and here > 0: _march(Painting.trail(here - 1, levels), smoothstep(0.0, 1.0, _marched))
	else: _army(Painting.stop(here, levels) - Vector2(_side(here) * 21.0, 0))
	stage.draw_set_transform(Vector2.ZERO)
	if _marched >= 1.0: for k in ways.size(): _sign(k)
	stage.draw_rect(Rect2(Vector2.ZERO, stage.size), Color("967382"), false, 2.0)


func _plate(at: Rect2, fill: Color, edge: Color, thickness := 1) -> void:
	stage.draw_style_box(UI.box(fill, edge, thickness), at)


func _words(text: String, at: Rect2, pixels: int, tint: Color) -> void:
	var font := get_theme_default_font()
	var base := at.position.y + (at.size.y + font.get_ascent(pixels) - font.get_descent(pixels)) * 0.5
	stage.draw_string(font, Vector2(at.position.x, roundf(base)), text, HORIZONTAL_ALIGNMENT_CENTER, at.size.x, pixels, tint)


func _level(n: int) -> void:
	var at := to_screen(Painting.stop(n, levels))
	var here := n == level and not won
	var done := n < level or won
	var tint := UI.GOLD if here else UI.ICE if done else UI.FAINT
	var seal := Rect2(at - SEAL * BIG, SEAL * BIG * 2.0)
	_plate(seal, tint if here else UI.INK, tint, 2)
	_words(str(n + 1), seal, 29, UI.INK if here else tint)
	if here and not ways.is_empty(): return # the signs of the ways hang there
	var badge := Rect2(at.x + 25.0 if _side(n) > 0.0 else at.x - 199.0, at.y - 17.0, 174.0, 34.0)
	_plate(badge, Color("181226ed"), tint.darkened(0.35))
	var text: String = names[n] if n < names.size() else ""
	if done and n < beaten.size() and beaten[n] != &"": # what was fought there
		text = "Rested" if beaten[n] == &"camp" else "Cleared"
		var glyph := Glyphs.of(beaten[n])
		stage.draw_texture_rect(glyph, Rect2(badge.position + Vector2(10, 5), glyph.get_size() * 2.0), false)
		badge = badge.grow_side(SIDE_LEFT, -36.0)
	_words(text, badge, 22, tint)


func _sign(k: int) -> void:
	var tint := UI.PAPER if k == hot else UI.ALERT if level == levels - 1 else UI.GOLD
	var box := Rect2(to_screen(_sign_at(k) - SIGN), SIGN * BIG * 2.0)
	if k == hot: box.position.y -= 3.0
	_plate(box, Color("343047") if k == hot else UI.INK, tint, 2)
	var glyph := Glyphs.of(ways[k])
	stage.draw_texture_rect(glyph, Rect2((box.get_center() - glyph.get_size()).round(), glyph.get_size() * 2.0), false)


func _box(x: float, y: float, w: float, h: float, c: Color) -> void:
	stage.draw_rect(Rect2(floorf(x), floorf(y), w, h), c)


func _march(way: PackedVector2Array, t: float) -> void:
	for k in 7:
		var i := int(t * (way.size() - 1)) - k * 3
		if i >= 0: _man(way[i], k)


func _army(at: Vector2) -> void:
	for k in 7: _man(at - Vector2(k * 2.6 - 8.0, 0), k)


func _man(at: Vector2, k: int) -> void:
	const CLOTH: Array[Color] = [Color(0.37, 0.90, 0.88), Color(0.81, 0.42, 0.10), Color(0.47, 0.28, 0.71), Color(0.76, 0.71, 0.64), Color(0.81, 0.42, 0.10), Color(0.14, 0.53, 0.47), Color(0.71, 0.18, 0.17)]
	var up := float(int(_clock * 7.0 + k) % 2) if _marched < 1.0 else 0.0
	_box(at.x, at.y - 3 - up, 2, 3, UI.INK)
	_box(at.x, at.y - 5 - up, 2, 2, flag if k == 0 else CLOTH[k])
	_box(at.x, at.y - 6 - up, 2, 1, Color(0.90, 0.72, 0.58))
	if k == 0: # the standard goes first
		_box(at.x + 2, at.y - 13 - up, 1, 13, UI.INK)
		_box(at.x + 3, at.y - 13 - up, 6, 4, flag)
