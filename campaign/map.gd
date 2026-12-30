extends Node

const UI := preload("res://ui/kit.gd")
const ART := [preload("res://ui/bastion.png"), preload("res://ui/trilith.png"), preload("res://ui/orrery.png")]
const FRONT := [Color("ffac70"), Color("79e2c1"), Color("c4afff")]
const MID := HORIZONTAL_ALIGNMENT_CENTER
const RIGHT := HORIZONTAL_ALIGNMENT_RIGHT
const SpirePanel := preload("res://campaign/spire_panel.gd")
@export var in_spire := false
var run := Ascent.new()
var hunt := Hunt.new()
var panel: Control
var catalogue := -1
var ledger := ""
var _highlight := -1


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = UI.INK
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.draw.connect(_sky.bind(bg))
	panel = Control.new()
	bg.add_child(panel)
	panel.theme = preload("res://ui/theme.tres")
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.position -= Vector2(600, 340)
	panel.size = Vector2(1200, 680)
	panel.draw.connect(_chart)
	_refresh()


func _sky(bg: Control) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 52
	var centre := bg.size / 2
	for i in 24:
		bg.draw_circle(centre, 868 - 30 * i, Color("563f7504"))
	for r in [303, 321, 490, 495, 690]:
		bg.draw_arc(centre, r, 0, TAU, 180, Color("59496863"), 1.0, true)
	for i in 120:
		var v := Vector2.RIGHT.rotated(i * TAU / 120)
		bg.draw_line(centre + v * 490, centre + v * (478 if i % 5 == 0 else 485), Color("59496863"))
	for i in 460:
		var p := Vector2(rng.randf() * bg.size.x, rng.randf() * bg.size.y)
		if i % 23 == 0: UI.star(bg, p, 4, Color("d5b8888a"))
		else: bg.draw_rect(Rect2(p.round(), Vector2.ONE * (1 + i % 2)), Color("d7caf945"))


func _chart() -> void:
	var emblem := Vector2(50, 37)
	for r in [24, 28]:
		panel.draw_arc(emblem, r, 0, TAU, 64, UI.GOLD, 1, true)
	for i in 4:
		var dir := Vector2.RIGHT.rotated(i * PI / 2 + PI / 4)
		panel.draw_line(emblem + dir * 13, emblem + dir * 32, UI.GOLD, 2, true)
	UI.star(panel, emblem, 36, UI.GOLD)
	UI.star(panel, emblem, 17, UI.INK)
	UI.star(panel, emblem, 9, UI.ICE)
	for y in [83, 604]:
		panel.draw_line(Vector2(20, y), Vector2(1180, y), Color("81687a"))
		for x in [20, 1180]: UI.star(panel, Vector2(x, y), 6, UI.GOLD)
	if not in_spire and catalogue < 0 and hunt.phase == Hunt.Phase.MAP: _routes()


func _point(id: int) -> Vector2:
	if id == 0: return Vector2(600, 568)
	if id < 3: return Vector2(400 if id == 1 else 1000, 517)
	return Vector2(200 + (id % 3) * 400, 464 - floori(id / 3.0 - 1) * 45)


func _routes() -> void:
	for i in range(1, 12):
		var a := _point(i)
		var b := _point(Hunt.NEXT[i])
		var tint := Color("6c607e")
		for j in hunt.positions.size():
			var loc: int = hunt.positions[j]
			while loc > 0:
				if loc == i:
					tint = FRONT[j] if _highlight == j else FRONT[j].darkened(0.34)
					if _highlight == j: break
				loc = Hunt.NEXT[loc]
			if loc == i: break
		var via := Vector2(a.x, b.y)
		panel.draw_line(a, via, tint, 2)
		if a.x != b.x: panel.draw_line(via, b, tint, 2)
		var tip := a.lerp(via, 0.56)
		panel.draw_colored_polygon(PackedVector2Array([tip + Vector2(-5,-4),tip + Vector2(5,-4),tip + Vector2(0,2)]),tint)


func _route_labels() -> void:
	for i in Hunt.NAMES.size():
		var front := hunt.positions.find(i)
		var colour: Color = UI.GOLD if i == 0 or hunt.positions.count(i) > 1 else FRONT[front] if front >= 0 else UI.FAINT
		var extent := Vector2(204, 40) if i == 0 else Vector2(162, 30)
		var title: String = Hunt.NAMES[i]
		if i == 0: title = "CAPITAL KEEP"
		if hunt.positions.count(i) > 1: title += "   x2"
		var tile := UI.label(panel, title, Rect2(_point(i) - extent / 2, extent), 24 if i == 0 else 21, colour, MID)
		tile.add_theme_stylebox_override("normal", UI.box(Color("35293a") if i == 0 else UI.PANEL, colour if front >= 0 or i == 0 else UI.LINE))
		if i == 0 or front >= 0:
			tile.draw.connect(_node_stars.bind(tile, colour))


func _node_stars(tile: Label, tint: Color) -> void:
	for x in [0, tile.size.x]:
		UI.star(tile, Vector2(x, tile.size.y / 2), 7, tint)


func _header() -> void:
	UI.label(panel, "A S T R A L   C O N C O R D", Rect2(101,0,410,22), 17, UI.GOLD)
	UI.label(panel, "The Astral Spire" if in_spire else "The Great Hunt", Rect2(98,14,490,56), 54)
	var headings := ["TURN","WALLS","RELICS","INTEL"]
	var values := [str(hunt.turn), str(hunt.walls), str(hunt.relics), "+15 AP" if hunt.intel else "None"]
	if in_spire:
		headings = ["RUN", "FLOOR", "RELICS", "TIME"]
		values = [str(run.run_seed),"%d / 5" % run.level,str(run.relics.size()),"%d:%02d" % [int(run.seconds)/60, int(run.seconds)%60]]
	for i in 4:
		var x := 600 + 150 * i
		var tint := UI.ICE if (i == 3 and hunt.intel and not in_spire) or (i == 1 and in_spire) else UI.GOLD
		UI.label(panel, headings[i], Rect2(x,9,140,20), 18, UI.FAINT, MID)
		UI.label(panel, values[i], Rect2(x,28,140,42), 35, tint, MID)
		if i > 0:
			var line := ColorRect.new()
			line.color = UI.LINE
			line.position = Vector2(x - 6, 16)
			line.size = Vector2(1,42)
			panel.add_child(line)


func _picture(parent: Control, index: int, at: Vector2) -> TextureRect:
	var art := TextureRect.new()
	art.texture = ART[index]
	art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.position = at
	art.size = Vector2(360,128)
	parent.add_child(art)
	return art


func _card(i: int) -> void:
	var loc: int = hunt.positions[i]
	var active := loc >= 0
	var titan := Hunt.TITANS[i]
	var place: String = Hunt.NAMES[loc] if active else "Defeated"
	var tint: Color = FRONT[i]
	var b := UI.button(panel, place + "   " + titan.title, Rect2(16 + 400 * i,132,368,208), _fight.bind(i), active)
	# Keep the button's complete name for screen readers while laying out its own text and art.
	for key in ["font_color", "font_disabled_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		b.add_theme_color_override(key, Color.TRANSPARENT)
	b.add_theme_stylebox_override("normal", UI.box(UI.PANEL, tint.darkened(0.2), 2))
	b.add_theme_stylebox_override("hover", UI.box(Color("343047"), tint, 3))
	b.add_theme_stylebox_override("pressed", UI.box(Color("384156"), UI.ICE, 3))
	_picture(b, i, Vector2(4,4))
	UI.label(b, titan.title, Rect2(16,136,205,39), 35)
	UI.label(b, place, Rect2(17,172,200,26), 22, tint)
	if not active:
		b.modulate = Color("aba0c1")
		return
	var age := "Hardened" if hunt.age[i] >= 2 else "Age %d" % hunt.age[i]
	var badge := UI.label(b, age, Rect2(12,12,98 if hunt.age[i] >= 2 else 66,26), 19, UI.ALERT if hunt.age[i] >= 2 else UI.PAPER, MID)
	badge.add_theme_stylebox_override("normal", UI.box(Color("131120ed")))
	var steps := 0
	while loc > 0:
		loc = Hunt.NEXT[loc]
		steps += 1
	var action := UI.label(b, "Intercept  >", Rect2(229,143,122,31), 22, UI.INK, MID)
	action.add_theme_stylebox_override("normal", UI.box(tint))
	var timing := "Breach next turn" if steps == 1 else "%d turns to Keep" % steps
	UI.label(b, timing, Rect2(215,174,150,26), 19, UI.ALERT if steps == 1 else UI.FAINT, MID)
	b.tooltip_text = titan.tactics if titan.tactics else "Break the chest and attack the core."
	b.mouse_entered.connect(_emphasize.bind(i))
	b.mouse_exited.connect(_emphasize.bind(-1))
	b.focus_entered.connect(_emphasize.bind(i))
	b.focus_exited.connect(_emphasize.bind(-1))


func _emphasize(index: int) -> void:
	_highlight = index
	panel.queue_redraw()


func _refresh() -> void:
	for child in panel.get_children():
		panel.remove_child(child)
		child.queue_free()
	_emphasize(-1)
	_header()
	if catalogue >= 0:
		_archive()
		return
	if in_spire:
		var view := SpirePanel.new()
		panel.add_child(view)
		view.enter_floor.connect(_climb)
		view.refresh.connect(_refresh)
		view.restart.connect(_new_run)
		view.hunt_requested.connect(_mode.bind(false))
		view.archive_requested.connect(_browse.bind(0))
		view.skirmish_requested.connect(_classic)
		view.build(run)
		return
	match hunt.phase:
		Hunt.Phase.MAP:
			UI.label(panel, "Choose a titan to intercept", Rect2(16,89,490,38), 28)
			UI.label(panel, "Other titans advance each turn. A defeat or breach costs one wall.", Rect2(490,89,694,38), 21, UI.FAINT, RIGHT)
			for i in hunt.positions.size(): _card(i)
			_route_labels()
			UI.button(panel, "Hero archive", Rect2(16,624,192,48), _browse.bind(0))
			UI.button(panel, "Classic skirmish", Rect2(220,624,202,48), _classic)
			UI.primary(UI.button(panel, "Astral Spire", Rect2(485,624,230,48), _mode.bind(true)))
			UI.label(panel, "Armour rises at age 2.", Rect2(728,624,250,48), 20, UI.FAINT, MID)
			UI.button(panel, "Pass turn", Rect2(988,624,196,48), _wait)
		Hunt.Phase.SALVAGE:
			_salvage()
		Hunt.Phase.WON, Hunt.Phase.LOST:
			var won := hunt.phase == Hunt.Phase.WON
			UI.label(panel, "VICTORY" if won else "DEFEAT", Rect2(0,205,1200,35), 25, UI.ICE if won else UI.ALERT, MID)
			UI.label(panel, "The Keep stands" if won else "The Keep has fallen", Rect2(0,250,1200,80), 66, UI.GOLD, MID)
			UI.primary(UI.button(panel, "New hunt", Rect2(472,390,256,54), _new_hunt))


func _mode(spire: bool) -> void:
	in_spire = spire
	_refresh()


func _new_run() -> void:
	run = Ascent.new()
	_refresh()


func _new_hunt() -> void:
	hunt = Hunt.new()
	_refresh()


func _classic() -> void:
	_open_battle(preload("res://battle/battle.tscn").instantiate())


func _climb() -> void:
	_open_battle(run.deploy())


func _salvage() -> void:
	var defeated := Hunt.TITANS[hunt.target]
	_picture(panel, hunt.target, Vector2(420,112))
	UI.label(panel, defeated.title + " defeated", Rect2(0,249,1200,52), 46, UI.GOLD, MID)
	UI.label(panel, ledger, Rect2(0,303,1200,66), 23, UI.FAINT, MID)
	UI.label(panel, "Choose one reward for this hunt", Rect2(0,386,1200,42), 28, UI.ICE, MID)
	var harvest := "Harvest Core"
	var effect := ""
	match defeated.id:
		&"orrery":
			harvest = "Orrery Feather"
			effect = "The feather also grants 20% faster projectiles and protection from wind penalties."
		&"bastion":
			harvest = "Rampart Hinge"
			effect = "The hinge also grants braced spears +25 armour and immunity to frontal knockback."
	UI.button(panel, harvest + "\n+1 Focus per second", Rect2(36,445,360,80), _take.bind(0))
	UI.button(panel, "Autopsy Blueprint\n" + ("Already acquired" if hunt.intel else "+15 points of piercing"), Rect2(420,445,360,80), _take.bind(1), not hunt.intel)
	UI.button(panel, "Fortify Keep\n+1 wall", Rect2(804,445,360,80), _take.bind(2))
	UI.label(panel, effect, Rect2(0,542,1200,34), 21, UI.FAINT, MID)


func _take(choice: int) -> void:
	hunt.reward(choice)
	_refresh()


func _wait() -> void:
	hunt.wait_turn()
	_refresh()


func _fight(index: int) -> void:
	_open_battle(hunt.intercept(index))


func _open_battle(b: Battle) -> void:
	if not b: return
	panel.get_parent().hide()
	add_child(b)
	var hud := b.get_node("Hud") as Hud
	hud.map_requested.connect(_return_to_map.bind(b))
	if b.hero: b.ended.connect(_finish.bind(b))
	else: hud.retry_requested.connect(_retry.bind(b))


func _retry(b: Battle) -> void:
	b.queue_free()
	await b.tree_exited
	_classic()


func _return_to_map(b: Battle) -> void:
	if b.hero:
		if b.started: return
		if in_spire: run.withdraw()
		else: hunt.withdraw()
	b.queue_free()
	panel.get_parent().show()
	_refresh()


func _finish(won: bool, b: Battle) -> void:
	ledger = "%d survivors    •    %ds\n" % [b.soldiers_left(), int(b.clock.now)]
	for p in b.boss.parts: ledger += "   %s  %d dmg   " % [p.def.title, roundi(p.def.hp - p.hp)]
	if in_spire: run.resolve(won,b.clock.now,b.soldiers_left())
	else: hunt.resolve(won)
	await get_tree().create_timer(2.0, true, false, true).timeout
	b.queue_free()
	panel.get_parent().show()
	_refresh()


func _browse(index: int) -> void:
	catalogue = index
	_refresh()


func _archive() -> void:
	var key: String = ["vaelor","vance","temur","syla"][catalogue]
	var hero: HeroDef = load("res://data/heroes/%s.tres" % key)
	var role := "Campaign commander" if catalogue == 0 else "Design preview"
	UI.label(panel, "HERO ARCHIVE    /    %d OF 4" % (catalogue + 1), Rect2(20,104,320,28), 20, UI.GOLD)
	UI.label(panel, "%s    /    %s    /    %s" % [hero.faction,hero.essence,role], Rect2(500,104,680,28), 20, UI.ICE, RIGHT)
	UI.label(panel, hero.title, Rect2(20,138,1160,54), 44)
	UI.paragraph(panel, hero.aura, Rect2(20,194,1160,52), 21, UI.FAINT)
	for i in hero.abilities.size():
		var skill := hero.abilities[i]
		var slot := Panel.new()
		panel.add_child(slot)
		slot.position = Vector2(20 + 590 * (i % 2), 256 + 169 * (i / 2))
		slot.size = Vector2(570,154)
		slot.add_theme_stylebox_override("panel", UI.box(UI.PANEL, UI.LINE))
		UI.label(slot, skill.title, Rect2(18,10,344,38), 27, UI.GOLD)
		UI.label(slot, "%d Focus   /   %ds cooldown" % [skill.focus,skill.cooldown], Rect2(318,10,234,38), 19, UI.ICE, RIGHT)
		UI.paragraph(slot, skill.effect, Rect2(18,45,534,96), 21)
	UI.button(panel, "<  Previous", Rect2(20,624,202,48), _browse.bind(posmod(catalogue - 1,4)))
	UI.primary(UI.button(panel, "Return to map", Rect2(484,624,232,48), _browse.bind(-1)))
	UI.button(panel, "Next  >", Rect2(978,624,202,48), _browse.bind((catalogue + 1) % 4))
