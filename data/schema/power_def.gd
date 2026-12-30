class_name PowerDef
extends Resource
## One command of the hero, or of the standard bearers. It costs resolve, which grows slowly and jumps when the army achieves something.
## Every number does its own small thing, so a new command is a new file.

enum Reach { STANDARD, CHOSEN, SHOOTERS, ARMY, GIANT }

@export var id: StringName
@export var title := ""
@export var text := ""
@export var cost := 25.0
## Who feels it: everybody near the standard, the chosen regiments, everybody who shoots, the whole army, or the giant.
## In a battle between armies the giant stands for one enemy regiment.
@export var reach := Reach.STANDARD
## Near the standard means this many times its aura.
@export var wide := 1.5
## The hero must be this close to the giant to reach it.
@export var distance := 60.0

@export_group("At once")
@export var leadership := 0.0
@export var stamina := 0.0
## Regiments that run obey again.
@export var rallies := false
## Everybody shoots now.
@export var reloads := false
## Share of the fallen who get up again, and share of their wounds that close.
@export_range(0.0, 1.0) var revives := 0.0
@export_range(0.0, 1.0) var heals := 0.0
## A blow from the sky on the part that is aimed at.
@export var strikes := 0.0
@export_range(0.0, 1.0) var pierces := 0.8
## The same blow on a regiment: harm to a man in the middle of the circle, and how wide it is. Friends are hurt, too.
@export var strike_harm := 0.0
@export var strike_radius := 0.0

@export_group("For a while")
@export var seconds := 0.0
## Harm that gets through, and what a blow or a shot of theirs is worth.
@export var harm := 1.0
@export var strength := 1.0
@export var speed := 1.0
@export var charge := 1.0
## A blow of the giant comes back this many times, as if they were braced.
@export var reflect := 1.0

@export_group("For a while, on the giant or an enemy regiment")
## It cannot walk or charge, and a flying one is pulled down. A held regiment still strikes and shoots.
@export var holds := false
## It finds nobody to strike at.
@export var blinds := false
## Its time runs at this share, and harm to it counts this many times.
@export_range(0.1, 1.0) var slows := 1.0
@export var exposes := 1.0


func problems() -> PackedStringArray:
	var out := PackedStringArray()
	if id == &"" or title == "" or text == "": out.append("no id, title or text")
	if cost <= 0.0 or cost > 100.0: out.append("it can never be paid, or costs nothing")
	if leadership <= 0.0 and stamina <= 0.0 and not rallies and not reloads and revives <= 0.0 and heals <= 0.0 and strikes <= 0.0 and seconds <= 0.0: out.append("it does nothing")
	if (harm != 1.0 or strength != 1.0) and seconds <= 0.0: out.append("its effect lasts no time")
	if works_on_giant() != (reach == Reach.GIANT): out.append("what it does and whom it reaches do not fit")
	if strikes > 0.0 and (strike_harm <= 0.0 or strike_radius <= 0.0): out.append("it strikes, but does nothing to a regiment")
	return out


func works_on_giant() -> bool:
	return strikes > 0.0 or holds or blinds or slows < 1.0 or exposes > 1.0
