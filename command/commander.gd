class_name Commander
extends Node3D
## Turns mouse and keys into orders. It uses the same functions as any other caller (tests, later an AI ally):
## order_line, order_point, order_attack, order_formation, order_halt. Everything works during the tactical pause.

signal selection_changed

@export var battle: Battle
@export var rig: CameraRig
@export var signs: Signs

const DRAG := 7.0 ## pixels before a press becomes a drag
## The five battle formations and their keys.
const FORMATIONS: Dictionary[Key, StringName] = { KEY_Z: &"shieldwall", KEY_X: &"square", KEY_C: &"loose", KEY_V: &"wedge", KEY_B: &"firing_line" }
## Keys for the commands of the standard, in the order of RulesDef.powers.
const POWERS: Array[Key] = [KEY_R, KEY_T, KEY_F, KEY_G]

@onready var preview: MultiMeshInstance3D = $Preview
@onready var arrows: MeshInstance3D = $Arrows

var selected: Array[Regiment] = []
var hovered: Regiment
var groups: Dictionary[int, Array] = {}

var _left_from := Vector2.INF
var _right_from := Vector2.INF
var _mouse := Vector2.ZERO
var _plan: Dictionary[Regiment, Placement] = {}


func _ready() -> void:
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	var quad := PlaneMesh.new()
	quad.size = Vector2(0.62, 0.62)
	m.mesh = quad
	preview.multimesh = m
	arrows.mesh = ImmediateMesh.new()


# ---- orders ----

## The front rank stands on the line from a to b.
func order_line(regiments: Array[Regiment], a: Vector2, b: Vector2) -> void:
	_give(_legal(Placement.along_line(_able(regiments), a, b)))


func order_point(regiments: Array[Regiment], at: Vector2) -> void:
	if not regiments.is_empty(): _give(_legal(Placement.around_point(_able(regiments), at, battle.focus(at, regiments[0].hostile))))


func order_attack(regiments: Array[Regiment], target: Target, limb := -1) -> void:
	if target is BossPart and not target.is_open(): target = battle.boss.guard_of(target) # first what covers it
	if target == null or battle.over: return
	for r in _able(regiments): r.attack(target, limb)


## Everybody who knows this formation takes it. If they all have it already, they go back to their usual one.
func order_formation(regiments: Array[Regiment], id: StringName) -> void:
	var able := _able(regiments).filter(func(r: Regiment) -> bool: return r.def.knows(id) != null)
	var back := able.all(func(r: Regiment) -> bool: return r.form.id == id)
	var plan: Dictionary[Regiment, Placement] = {}
	for r: Regiment in able:
		var next := r.def.formation if back else r.def.knows(id)
		if next == r.form: continue
		if r.order == Regiment.Order.ATTACK: r.attack_in(next)
		else: plan[r] = r.in_formation(next)
	_give(_legal(plan))


## A command of the standard bearers. Says why when it cannot be given.
func order_power(p: PowerDef) -> void:
	if battle.powers.use(p, _able(selected)) or not battle.fighting(): return
	if battle.powers.bearer() == null: battle.said.emit("There is nobody left to give commands.")
	elif p.reach == PowerDef.Reach.GIANT and battle.powers.resolve >= p.cost: battle.said.emit("%s is too far from the enemy." % battle.powers.bearer().def.title)
	elif battle.powers.resolve < p.cost: battle.said.emit("%s needs %d resolve." % [p.title, p.cost])
	else: battle.said.emit("Choose a regiment first." if p.reach == PowerDef.Reach.CHOSEN else "Nobody is near enough.")


func order_halt(regiments: Array[Regiment]) -> void:
	for r in _able(regiments): r.halt()


func _able(regiments: Array[Regiment]) -> Array[Regiment]:
	return regiments.filter(func(r: Regiment) -> bool: return r.obeys())


## Before the battle nobody may stand north of the line in the BattleDef. The preview shows it, too.
func _legal(plan: Dictionary[Regiment, Placement]) -> Dictionary[Regiment, Placement]:
	if battle.started: return plan
	for r in plan:
		var north := INF
		for p in plan[r].places(r.count()): north = minf(north, p.y)
		plan[r].middle.y += maxf(0.0, battle.def.deploy_from - north)
	return plan


func _give(plan: Dictionary[Regiment, Placement]) -> void:
	for r in plan: r.move_to(plan[r])


# ---- choosing regiments ----

func select(regiments: Array[Regiment], add := false) -> void:
	var next: Array[Regiment] = selected.duplicate() if add else ([] as Array[Regiment])
	for r in regiments:
		if add and r in next: next.erase(r)
		elif r.obeys(): next.append(r)
	for r in selected: r.selected = false
	selected = next
	for r in selected: r.selected = true
	selection_changed.emit()


func regiment_at(screen: Vector2, among: Array[Regiment] = battle.regiments) -> Regiment:
	var best: Regiment = null
	var near := 16.0
	var camera := rig.camera
	var point := rig.meet_ground(screen)
	for r in among:
		if not r.is_alive(): continue
		var flag := camera.unproject_position(battle.field.on_ground(r.middle, 6.5))
		if flag.distance_to(screen) < near:
			near = flag.distance_to(screen)
			best = r
		if point.distance_to(r.middle) > r.spread + 3.0: continue
		for i in r.soldiers.ranks:
			var d := camera.unproject_position(battle.field.on_ground(r.soldiers.at(i, battle.clock.now), 0.9)).distance_to(screen)
			if d < near:
				near = d
				best = r
	return best


func regiments_in(box: Rect2) -> Array[Regiment]:
	var out: Array[Regiment] = []
	for r in battle.regiments:
		if not r.is_alive(): continue
		var inside := 0
		for i in r.soldiers.ranks: if box.has_point(rig.camera.unproject_position(battle.field.on_ground(r.soldiers.at(i, battle.clock.now), 0.9))): inside += 1
		if inside >= mini(4, r.count()): out.append(r)
	return out


## A ring, the stone of the giant, or the men of an enemy regiment that still obeys.
func target_at(screen: Vector2) -> Target:
	var target := signs.target_at(screen)
	if target: return target
	if battle.boss: return battle.boss.pick(rig.camera.project_ray_origin(screen), rig.camera.project_ray_normal(screen))
	return regiment_at(screen, battle.enemies.filter(func(r: Regiment) -> bool: return r.is_open()))


# ---- mouse and keys ----

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion: _on_move(event)
	elif event is InputEventMouseButton: _on_button(event)
	elif event is InputEventKey and event.pressed and not event.echo: _on_key(event)


func _on_move(event: InputEventMouseMotion) -> void:
	_mouse = event.position
	if event.button_mask & MOUSE_BUTTON_MASK_MIDDLE: rig.slide(-event.relative * 0.06 * lerpf(1.0, 4.0, rig.zoom))
	if _left_from != Vector2.INF: signs.box = Rect2(_left_from, _mouse - _left_from).abs() if _left_from.distance_to(_mouse) > DRAG else Rect2()
	if _right_from != Vector2.INF and _left_from == Vector2.INF: _plan_line()


func _on_button(event: InputEventMouseButton) -> void:
	_mouse = event.position
	match event.button_index:
		MOUSE_BUTTON_WHEEL_UP: if event.pressed: rig.zoom_by(-0.06)
		MOUSE_BUTTON_WHEEL_DOWN: if event.pressed: rig.zoom_by(0.06)
		MOUSE_BUTTON_LEFT:
			if event.pressed:
				_left_from = _mouse
				_cancel_plan()
			elif _left_from != Vector2.INF: _finish_left(event.shift_pressed)
		MOUSE_BUTTON_RIGHT:
			if event.pressed: _right_from = _mouse
			elif _right_from != Vector2.INF: _finish_right()


func _finish_left(add: bool) -> void:
	var from := _left_from
	_left_from = Vector2.INF
	signs.box = Rect2()
	if from.distance_to(_mouse) > DRAG: return select(regiments_in(Rect2(from, _mouse - from).abs()), add)
	var target := signs.target_at(_mouse)
	if target and not selected.is_empty(): return order_attack(selected, target, signs.limb_at(_mouse))
	var r := regiment_at(_mouse)
	if r == null and not selected.is_empty(): # nobody of ours stands there: did the player mean the foe?
		target = target_at(_mouse)
		if target: return order_attack(selected, target)
	var one: Array[Regiment] = []
	if r: one.append(r)
	select(one, add)


func _finish_right() -> void:
	var dragged := not _plan.is_empty()
	var from := _right_from
	if selected.is_empty(): return _cancel_plan()
	if dragged: _give(_plan)
	else:
		var target := target_at(from)
		if target: order_attack(selected, target, signs.limb_at(from))
		else: order_point(selected, rig.meet_ground(from))
	_cancel_plan()


func _plan_line() -> void:
	_plan.clear()
	if selected.is_empty() or _right_from.distance_to(_mouse) < DRAG: return _show_plan()
	_plan = _legal(Placement.along_line(_able(selected), rig.meet_ground(_right_from), rig.meet_ground(_mouse)))
	_show_plan()


func _cancel_plan() -> void:
	_right_from = Vector2.INF
	_plan.clear()
	_show_plan()


func _on_key(event: InputEventKey) -> void:
	var number := 10 if event.physical_keycode == KEY_0 else event.physical_keycode - KEY_1 + 1
	if number >= 1 and number <= 10:
		if event.ctrl_pressed: groups[number] = selected.duplicate()
		elif groups.has(number): select(Array(groups[number], TYPE_OBJECT, &"Node3D", Regiment))
		elif number <= battle.regiments.size(): select([battle.regiments[number - 1]])
	elif POWERS.find(event.physical_keycode) in range(battle.powers.known.size()) and not event.ctrl_pressed: order_power(battle.powers.known[POWERS.find(event.physical_keycode)])
	elif FORMATIONS.has(event.physical_keycode) and not event.ctrl_pressed: order_formation(selected, FORMATIONS[event.physical_keycode])
	elif event.is_action(&"tactical_pause"):
		if not battle.started: battle.begin()
		elif not battle.over: battle.clock.paused = not battle.clock.paused
	elif event.is_action(&"battle_speed"):
		if battle.started: battle.clock.next_speed()
	elif event.is_action(&"halt"): order_halt(selected)
	elif event.is_action(&"select_all"): select(battle.regiments)
	elif event.is_action(&"cancel"):
		if _right_from != Vector2.INF: _cancel_plan()
		else: select([])
	else: return
	get_viewport().set_input_as_handled()


# ---- what the ground shows ----

func _process(_delta: float) -> void:
	var idle := _left_from == Vector2.INF and _right_from == Vector2.INF
	var under := regiment_at(_mouse) if idle else null
	battle.pointed = target_at(_mouse) if under == null or signs.target_at(_mouse) else null
	if idle and battle.pointed is Regiment: under = battle.pointed
	if under != hovered:
		if hovered: hovered.hovered = false
		hovered = under
		if hovered: hovered.hovered = true
	if selected.any(func(r: Regiment) -> bool: return not r.obeys()): select(_able(selected))
	_draw_arrows()


func _show_plan() -> void:
	var spots := PackedVector2Array()
	for r in _plan: spots.append_array(_plan[r].places(r.count()))
	preview.multimesh.instance_count = spots.size()
	for i in spots.size():
		preview.multimesh.set_instance_transform(i, Transform3D(Basis(Vector3.UP, PI / 4), battle.field.on_ground(spots[i], 0.15)))


func _draw_arrows() -> void:
	var mesh := arrows.mesh as ImmediateMesh
	mesh.clear_surfaces()
	var strips: Array[Array] = []
	const MOVE := Color(1.0, 0.86, 0.32)
	const ATTACK := Color(1.0, 0.25, 0.16)
	const BRACE := Color(0.35, 0.68, 1.0)
	var dots: Array[Array] = []
	for r in _plan: # which way they will look
		var p := _plan[r]
		var front := p.middle + p.forward * (p.form.depth(p.files, r.count()) * 0.5 + 1.2)
		strips.append([front, front + p.forward * 4.0, MOVE])
	if _plan.is_empty():
		for r in selected:
			if not r.obeys(): continue
			if r.order == Regiment.Order.ATTACK and r.target and r.def.is_ranged(): dots.append([r, r.target])
			elif r.order == Regiment.Order.ATTACK and r.target: strips.append([r.middle, r.target.foot(r.limb), ATTACK])
			elif r.order == Regiment.Order.MOVE and r.middle.distance_to(r.placement.middle) > 2.5: strips.append([r.middle, r.placement.middle, MOVE])
			if r.is_braced():
				var deep := r.form.depth(r.placement.files, r.count()) * 0.5 + 0.8
				var ways: Array[Vector2] = [r.placement.forward]
				if r.form.all_round: ways.append_array([-r.placement.forward, r.placement.right(), -r.placement.right()])
				var from := r.middle if r.placement.ring <= 0.0 else r.middle - r.placement.forward * deep
				for way in ways: strips.append([from + way * deep, from + way * (deep + 2.4), BRACE])
	if strips.is_empty() and dots.is_empty(): return
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for s in strips: _arrow(mesh, s[0], s[1], s[2])
	for d in dots: _arc(mesh, d[0], d[1])
	mesh.surface_end()


func _arrow(mesh: ImmediateMesh, a: Vector2, b: Vector2, colour: Color) -> void:
	var way := (b - a).normalized()
	var side := Vector2(-way.y, way.x)
	var neck := b - way * minf(2.4, a.distance_to(b) * 0.6)
	var steps := maxi(1, int(a.distance_to(neck) / 4.0))
	var corner := func(p: Vector2) -> void:
		mesh.surface_set_color(colour)
		mesh.surface_add_vertex(battle.field.on_ground(p, 0.5))
	for i in steps:
		var p := a.lerp(neck, float(i) / steps)
		var q := a.lerp(neck, (i + 1.0) / steps)
		for v: Vector2 in [p - side * 0.35, p + side * 0.35, q + side * 0.35, p - side * 0.35, q + side * 0.35, q - side * 0.35]: corner.call(v)
	for v: Vector2 in [neck - side * 1.3, neck + side * 1.3, b]: corner.call(v)


## Dots along the way the missiles take. A flat shot also shows the ground that has to stay free: grey when friends stand on it.
func _arc(mesh: ImmediateMesh, r: Regiment, target: Target) -> void:
	const SIEGE := Color(1.0, 0.55, 0.12)
	const SHUT := Color(0.62, 0.6, 0.62)
	var colour := SHUT if r.is_blocked else SIEGE
	var from := battle.field.on_ground(r.middle, Regiment.MUZZLE)
	var goal := target.heart(target.nearest_limb(r.middle))
	var far := from.distance_to(goal)
	var side := rig.camera.global_basis.x * 0.32
	var up := rig.camera.global_basis.y * 0.32
	var n := maxi(4, int(far / 2.6))
	for k in range(1, n):
		var t := float(k) / n
		var p := from.lerp(goal, t) + Vector3(0, far * Shots.arc(r.def) * 4.0 * t * (1.0 - t), 0)
		mesh.surface_set_color(colour)
		for v: Vector3 in [p - side - up, p + side - up, p + side + up, p - side - up, p + side + up, p - side + up]: mesh.surface_add_vertex(v)
	if r.def.arc_type != RegimentDef.Arc.FLAT_LOS: return
	for i in r.soldiers.ranks:
		var line := battle.line_of_fire(battle.field.on_ground(r.soldiers.at(i, battle.clock.now), Regiment.MUZZLE), goal, r.def.friendly_fire_radius)
		if line: _arrow(mesh, line.a, line.b, colour)
