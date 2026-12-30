extends Control
## Expedition overview and relic draft. The map owns the run across mode switches.

signal enter_floor
signal refresh
signal restart
signal hunt_requested
signal archive_requested
signal skirmish_requested

const UI := preload("res://ui/kit.gd")
const MID := HORIZONTAL_ALIGNMENT_CENTER
const ISLANDS := [Vector2(84,211),Vector2(212,171),Vector2(116,130),Vector2(222,89),Vector2(162,47)]
const ACCENTS := [Color("ffaf78"), UI.ICE, Color("c5afff")]
const LAND_NAMES := {"dunes":"Desert", "snow":"Glacier", "meadow":"Woodland"}
var run: Ascent


func build(expedition: Ascent) -> void:
	run = expedition
	size = Vector2(1200,680)
	match run.phase:
		Ascent.Phase.CAMP: _camp()
		Ascent.Phase.REWARD: _draft()
		Ascent.Phase.WON, Ascent.Phase.LOST: _result()
	UI.button(self, "The Great Hunt", Rect2(16,624,196,48), hunt_requested.emit)
	UI.button(self, "Hero archive", Rect2(224,624,182,48), archive_requested.emit)
	UI.button(self, "Classic skirmish", Rect2(418,624,210,48), skirmish_requested.emit)
	UI.label(self, "Defeat ends the run. Relics last until the summit.", Rect2(635,624,549,48), 21, UI.FAINT, HORIZONTAL_ALIGNMENT_RIGHT)


func _camp() -> void:
	var art := TextureRect.new()
	art.texture = preload("res://ui/spire.png")
	art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	art.position = Vector2(18,105)
	art.size = Vector2(704,480)
	add_child(art)
	art.draw.connect(_frame.bind(art))
	for i in Ascent.SUMMIT:
		var here := run.level == i+1
		var done := run.level > i+1
		var tint := UI.GOLD if here else UI.ICE if done else UI.FAINT
		var centre: Vector2 = ISLANDS[i]*2
		var side := 1 if i % 2 == 0 else -1
		var text: String = Ascent.ROOMS[i]
		if i == Ascent.SUMMIT - 1: text = run.enemies[i].title
		if done: text = "Cleared"
		var x := centre.x + 35 if side == 1 else centre.x - 209
		var badge := UI.label(art,text,Rect2(x,centre.y-17,174,34),22,tint,MID)
		badge.add_theme_stylebox_override("normal",UI.box(Color("181226ed"),tint.darkened(0.35)))
		var seal := UI.label(art,str(i+1),Rect2(centre - Vector2(20,20),Vector2(40,40)),29,UI.INK if here else tint,MID)
		seal.add_theme_stylebox_override("normal",UI.box(tint if here else UI.INK,tint,2))
		if here:
			var step := UI.button(art,"",Rect2(minf(x,centre.x-21),centre.y-21,232,42), enter_floor.emit)
			step.flat = true
			step.tooltip_text = "Enter floor %d" % run.level
			for key in ["normal","hover","pressed","focus"]:
				step.add_theme_stylebox_override(key,UI.box(Color.TRANSPARENT,Color.TRANSPARENT if key == "normal" else UI.GOLD))
	var final := run.level == Ascent.SUMMIT
	var current := run.enemies[run.level-1]
	var card := Panel.new()
	add_child(card)
	card.position = Vector2(746,103)
	card.size = Vector2(438,484)
	card.add_theme_stylebox_override("panel",UI.box(UI.PANEL,UI.LINE))
	UI.label(card,"FINAL BOSS" if final else "FLOOR  %02d" % run.level,Rect2(23,15,200,30),22,UI.GOLD)
	UI.label(card,LAND_NAMES[run.lands[run.level-1]],Rect2(214,15,200,30),21,UI.FAINT,HORIZONTAL_ALIGNMENT_RIGHT)
	UI.label(card,current.title,Rect2(22,44,394,55),47)
	var goal := current.tactics if final else "Destroy all %d sentries to earn a relic and climb to the next floor." % current.parts.size()
	if goal.is_empty(): goal = "Break the chest, then strike the exposed core to claim the summit."
	UI.paragraph(card,goal,Rect2(23,103,392,63),23,UI.FAINT)
	if not final:
		var foes := PackedStringArray()
		for p in current.parts: foes.append(p.title)
		UI.label(card,"   /   ".join(foes),Rect2(23,170,394,36),21,UI.ALERT)
	else:
		UI.label(card,"Win this battle to complete your run.",Rect2(23,170,394,36),22,UI.ALERT)
	var section := UI.label(card,"RELICS    /    %d" % run.relics.size(),Rect2(23,224,392,36),19,UI.ICE)
	section.add_theme_stylebox_override("normal",UI.box(UI.INK,Color.TRANSPARENT,0,7))
	if run.relics.is_empty():
		UI.paragraph(card,"Choose one of three relics after each victory. Your army returns at full strength.",Rect2(23,269,392,90),21)
	for i in run.relics.size():
		var id := run.relics[i]
		var stamp := UI.label(card,Ascent.BOONS[id][0],Rect2(23 + (i%2)*201,272+(i/2)*44,190,36),21,UI.PAPER,MID)
		stamp.mouse_filter = Control.MOUSE_FILTER_STOP
		stamp.tooltip_text = Ascent.BOONS[id][1]
		stamp.add_theme_stylebox_override("normal",UI.box(UI.INK,ACCENTS[i%3]))
	UI.label(card,"Summit    /    " + run.enemies.back().title,Rect2(23,367,392,33),22,UI.FAINT,MID)
	var action := "Challenge the boss  >" if final else "Enter floor %d  >" % run.level
	UI.primary(UI.button(card, action, Rect2(23,409,392,53),enter_floor.emit))


func _frame(art: Control) -> void:
	art.draw_rect(Rect2(Vector2.ZERO,art.size).grow(1),Color("967382"),false,2)


func _draft() -> void:
	UI.label(self,"FLOOR %d CLEARED    /    %d SURVIVORS" % [run.level,run.survivors],Rect2(0,109,1200,31),22,UI.ICE,MID)
	UI.label(self,"Choose a relic",Rect2(0,148,1200,65),58,UI.GOLD,MID)
	UI.label(self,"Carry its effect through the rest of this run.",Rect2(0,215,1200,33),23,UI.FAINT,MID)
	for i in run.choices.size():
		var id := run.choices[i]
		var relic: Array = Ascent.BOONS[id]
		var tile := UI.button(self,"",Rect2(16+i*400,282,368,255),_take.bind(id))
		tile.accessibility_name = relic[0]
		tile.draw.connect(_gem.bind(tile,ACCENTS[i],id))
		UI.label(tile,relic[0],Rect2(12,104,344,42),34,ACCENTS[i],MID)
		var body := UI.paragraph(tile,relic[1],Rect2(18,144,332,81),22)
		body.horizontal_alignment = MID
	UI.label(self,"Next    /    Floor %d    /    %s" % [run.level+1,run.enemies[run.level].title],Rect2(0,548,1200,42),23,UI.GOLD,MID)


func _gem(tile: Button, tint: Color, id: int) -> void:
	var c := Vector2(184,59)
	tile.draw_arc(c,40,0,TAU,48,tint.darkened(0.3),1,true)
	for i in 6:
		UI.star(tile,c+Vector2.RIGHT.rotated(i*PI/3)*40,5,tint)
	var sides := 4 + id % 3
	for i in sides:
		var a := Vector2.UP.rotated(i*TAU/sides)
		var b := Vector2.UP.rotated((i+1)*TAU/sides)
		tile.draw_colored_polygon(PackedVector2Array([c,c+a*31,c+b*31]),tint.darkened(0.12*(i%4)))
	UI.star(tile,c,16,UI.INK)
	UI.star(tile,c,9,UI.PAPER)


func _take(id: int) -> void:
	run.choose(id)
	refresh.emit()


func _result() -> void:
	var won := run.phase == Ascent.Phase.WON
	UI.label(self,"VICTORY" if won else "RUN ENDED",Rect2(0,158,1200,40),26,UI.ICE if won else UI.ALERT,MID)
	UI.label(self,"The summit is yours" if won else "Fallen on floor %d" % run.level,Rect2(0,210,1200,79),67,UI.GOLD,MID)
	UI.label(self,"%s    /    %d floors cleared    /    %d relics    /    %d:%02d" % [run.enemies[run.level-1].title,run.level if won else run.level-1,run.relics.size(),int(run.seconds)/60,int(run.seconds)%60],Rect2(0,308,1200,46),25,UI.PAPER,MID)
	UI.primary(UI.button(self,"New run",Rect2(450,403,300,57),restart.emit))
	UI.label(self,"Start at floor 1 with a new route and no relics.",Rect2(0,482,1200,32),21,UI.FAINT,MID)
