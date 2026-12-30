class_name Effects
extends Node3D
## Dust, sparks, lamps, the beam and falling stone. Nothing here changes who wins.

const HOT := Color(1.0, 0.36, 0.66)

@onready var puffs: GpuRing = $Puffs
@onready var beam: MeshInstance3D = $Beam
@onready var beam_lamp: OmniLight3D = $BeamLamp
@onready var battle: Battle = owner

## Read by the camera.
var shake := 0.0

var _rubble: Array[Dictionary] = []
var _lamps: Array[Dictionary] = []
## Things that a command leaves for a while: chains, fog and the dome.
var _spells: Array[Dictionary] = []


func _ready() -> void:
	beam.mesh = Cards.mesh()


func _v(p: Vector3, w: float) -> Vector4:
	return Vector4(p.x, p.y, p.z, w)


func _spread(k: float) -> Vector3:
	return Vector3(battle.random.randf() - 0.5, battle.random.randf() - 0.5, battle.random.randf() - 0.5) * 2.0 * k


func puff(at: Vector3, speed: Vector3, radius: float, life: float, row: int, gravity := 0.0, glow := 0.0) -> void:
	puffs.write(_v(at, battle.clock.now), _v(speed, life), Vector4(radius, row, gravity, battle.random.randf()), Vector4(glow, 0.0, 0.0, 0.0))


func sparks(at: Vector3, n: int, speed: float, row := Ramp.FLESH) -> void:
	for i in n: puffs.write(_v(at, battle.clock.now), _v(_spread(speed) + Vector3(0, speed * 0.4, 0), battle.random.randf_range(0.2, 0.5)), Vector4(0.13, row, 18.0, battle.random.randf()), Vector4(1.0, 1.0, 0.0, 0.0))


func chips(at: Vector3, n: int) -> void:
	for i in n: puff(at, _spread(6.0) + Vector3(0, 3, 0), battle.random.randf_range(0.25, 0.6), battle.random.randf_range(0.6, 1.1), Ramp.ASH, 20.0)


## A ring of dust that rolls outwards.
func dust(at: Vector2, radius: float, n: int) -> void:
	var wet := battle.field.shore(at) < 0.0
	for i in n:
		var way := Vector2.from_angle(TAU * i / n + battle.random.randf() * 0.4)
		var p := battle.field.on_ground(at + way * radius * 0.5, 0.4)
		puff(p, Vector3(way.x, 0.0, way.y) * radius * battle.random.randf_range(1.2, 2.2) + Vector3(0, battle.random.randf_range(1.0, 3.0), 0), battle.random.randf_range(0.5, 1.2), battle.random.randf_range(0.7, 1.3), Ramp.CAP if wet else Ramp.PUFF)


## Earth thrown up.
func burst(at: Vector2, power: float) -> void:
	for i in int(12 + power * 6):
		var way := Vector2.from_angle(battle.random.randf() * TAU) * sqrt(battle.random.randf())
		var p := battle.field.on_ground(at + way * power * 0.5, 0.2)
		puff(p, Vector3(way.x * power * 1.6, battle.random.randf_range(5.0, 6.0 + power * 2.2), way.y * power * 1.6), battle.random.randf_range(0.3, 0.55) * sqrt(power) * 0.6, battle.random.randf_range(0.9, 1.7), Ramp.CLOD if battle.random.randf() < 0.45 else Ramp.PUFF, 21.0)


func lamp(at: Vector3, reach: float, seconds: float, colour := HOT) -> void:
	var l := OmniLight3D.new()
	l.light_color = colour
	l.omni_range = reach
	l.omni_attenuation = 0.8
	l.light_energy = 2.0
	add_child(l)
	l.global_position = at
	_lamps.append({ node = l, left = seconds, long = seconds })


## A block falls off its boss and stays on the field as rubble.
func shed(block: StoneBlock, from: Vector3, power: float) -> void:
	var piece := MeshInstance3D.new()
	piece.mesh = block.mesh
	piece.material_override = block.material_override
	add_child(piece)
	piece.global_transform = block.global_transform
	piece.set_instance_shader_parameter(&"look", Vector4(Ramp.FLESH if block.glows else Ramp.STONE, fmod(block.look * 0.377, 1.0), 0.8, 0.2))
	piece.set_instance_shader_parameter(&"state", Vector4(0.0, 0.0, 0.0, 1.0))
	block.visible = false
	var away := (block.global_position - from).normalized()
	_rubble.append({ node = piece, speed = away * power + Vector3(0, battle.random.randf_range(3.0, 3.0 + power), 0) + _spread(3.0), spin = _spread(3.0), size = block.size, still = false })
	chips(block.global_position, 6)
	sparks(block.global_position, 5, 10.0)


func show_beam(from: Vector3, tip: Vector3, on: bool) -> void:
	beam.visible = on
	beam_lamp.visible = on
	if not on: return
	(beam.material_override as ShaderMaterial).set_shader_parameter("from", from)
	(beam.material_override as ShaderMaterial).set_shader_parameter("tip", tip)
	beam_lamp.global_position = tip + Vector3(0, 2.5, 0)


## Chains from the ground to the body of a giant, or over a regiment. foot: returns the middle on the ground, top: where they end.
func chain(foot_of: Callable, top_of: Callable, seconds: float) -> void:
	var nodes: Array[Node3D] = []
	for k in 6:
		var c := MeshInstance3D.new()
		c.mesh = Machines.chain()
		c.material_override = preload("res://art/prop.tres")
		add_child(c)
		nodes.append(c)
		var foot: Vector2 = foot_of.call() + Vector2.from_angle(k * TAU / 6.0 + 0.3) * 12.0
		c.set_meta(&"foot", foot)
		dust(foot, 1.2, 4)
	(nodes[0] as MeshInstance3D).material_override.set_shader_parameter("ramps", load("res://art/ramps_%s.png" % battle.def.land))
	_spells.append({ nodes = nodes, until = battle.clock.now + seconds, does = func() -> void:
		var top: Vector3 = top_of.call()
		for c in nodes:
			var foot := battle.field.on_ground(c.get_meta(&"foot"))
			var way := top - foot
			c.global_transform = Transform3D(Basis.looking_at(-way.normalized()) * Basis.from_scale(Vector3(1, 1, way.length() / Machines.CHAIN)), foot) })


## Mist around the head of a giant, or over a regiment: it sees nobody.
func fog(top_of: Callable, seconds: float) -> void:
	var none: Array[Node3D] = []
	_spells.append({ nodes = none, until = battle.clock.now + seconds, does = func() -> void:
		var top: Vector3 = top_of.call()
		for k in 2:
			var way := Vector2.from_angle(battle.random.randf() * TAU) * battle.random.randf_range(2.0, 8.0)
			puff(top + Vector3(way.x, battle.random.randf_range(-5.0, 3.0), way.y), Vector3(-way.y, 0.6, way.x) * 0.5, battle.random.randf_range(1.4, 2.6), 1.6, Ramp.CAP) })


## A shell of light over everybody near the hero.
func dome(b: Battle, radius: float, seconds: float) -> void:
	var shell := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 1.0
	ball.is_hemisphere = true
	shell.mesh = ball
	shell.material_override = preload("res://art/dome.tres")
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shell)
	var nodes: Array[Node3D] = [shell]
	var began := b.clock.now
	_spells.append({ nodes = nodes, until = b.clock.now + seconds, does = func() -> void:
		var from := b.powers.bearer()
		if from: shell.position = b.field.on_ground(from.middle, -0.5)
		var t := b.clock.now - began
		shell.scale = Vector3(radius, radius * 0.62, radius) * minf(1.0, t * 5.0) * (1.0 + 0.012 * sin(t * 9.0)) })


func tick(dt: float) -> void:
	for k in range(_spells.size() - 1, -1, -1):
		var s: Dictionary = _spells[k]
		if battle.clock.now < s.until: s.does.call()
		else:
			for n: Node3D in s.nodes: n.queue_free()
			_spells.remove_at(k)
	shake = maxf(0.0, shake - dt * (1.2 + shake * 2.2))
	for k in range(_lamps.size() - 1, -1, -1):
		var l: Dictionary = _lamps[k]
		l.left -= dt
		l.node.light_energy = 2.0 * maxf(0.0, l.left / l.long)
		if l.left <= 0.0:
			l.node.queue_free()
			_lamps.remove_at(k)
	for r in _rubble:
		if r.still: continue
		var node: MeshInstance3D = r.node
		r.speed.y -= 26.0 * dt
		var spin: Vector3 = r.spin
		if spin.length() > 0.01: node.global_basis = (Basis(spin.normalized(), spin.length() * dt) * node.global_basis).orthonormalized()
		node.global_position += r.speed * dt
		var at := Vector2(node.global_position.x, node.global_position.z)
		var floor_ := battle.field.height(at) + minf(r.size.x, minf(r.size.y, r.size.z)) * 0.3
		if node.global_position.y < floor_ and r.speed.y < 0.0:
			var hard: float = -r.speed.y
			node.global_position.y = floor_
			if hard > 5.0:
				dust(at, (r.size as Vector3).length() * 0.4, 5)
				shake = maxf(shake, minf(0.35, hard * 0.012))
			r.speed = Vector3(r.speed.x * 0.55, hard * 0.28 if hard > 4.0 else 0.0, r.speed.z * 0.55)
			r.spin *= 0.45
			r.still = hard < 3.0
