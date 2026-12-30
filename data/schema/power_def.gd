class_name PowerDef
extends Resource
## One command of the standard bearers. It costs resolve, which grows slowly and jumps when the army achieves something.
## Every number does its own small thing, so a new command is a new file.

enum Reach { STANDARD, CHOSEN, SHOOTERS }

@export var id: StringName
@export var title := ""
@export var text := ""
@export var cost := 25.0
## Who feels it: everybody near the standard, the chosen regiments, or everybody who shoots.
@export var reach := Reach.STANDARD
## Near the standard means this many times its aura.
@export var wide := 1.5

@export_group("At once")
@export var leadership := 0.0
@export var stamina := 0.0
## Regiments that run obey again.
@export var rallies := false
## Everybody shoots now.
@export var reloads := false

@export_group("For a while")
@export var seconds := 0.0
## Harm that gets through, and what a blow or a shot of theirs is worth.
@export var harm := 1.0
@export var strength := 1.0


func problems() -> PackedStringArray:
	var out := PackedStringArray()
	if id == &"" or title == "" or text == "": out.append("no id, title or text")
	if cost <= 0.0 or cost > 100.0: out.append("it can never be paid, or costs nothing")
	if leadership <= 0.0 and stamina <= 0.0 and not rallies and not reloads and seconds <= 0.0: out.append("it does nothing")
	if (harm != 1.0 or strength != 1.0) and seconds <= 0.0: out.append("its effect lasts no time")
	return out
