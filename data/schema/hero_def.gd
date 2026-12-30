class_name HeroDef
extends Resource
## A hero and the faction that follows: the guard on the field, four commands, a gift, and the regiments of that people.

@export var id: StringName
@export var title := ""
@export var epithet := ""
@export var faction := ""
## How it plays, in one or two lines.
@export var text := ""
## Which picture of art/hero_portraits.png, and where the face is on it.
@export var picture := 0
@export var face := Rect2(30, 14, 36, 36)
## Row on the ramps, see Ramp.
@export var colour := 0

@export_group("Play")
## The regiment that the hero leads. Its role is COMMANDER.
@export var guard: RegimentDef
@export var powers: Array[PowerDef]
## Every climb starts with it.
@export var gift: BoonDef
## Offered only to this hero, among the other boons.
@export var boons: Array[BoonDef]

@export_group("Army")
## The first army, without the guard. Whoever stands twice among the recruits is offered twice as often.
@export var start: Array[RegimentDef]
@export var recruits: Array[RegimentDef]


func portrait() -> AtlasTexture:
	return _cut(Rect2(picture * 96, 0, 96, 112))


func face_picture() -> AtlasTexture:
	return _cut(Rect2(face.position + Vector2(picture * 96, 0), face.size))


func _cut(where: Rect2) -> AtlasTexture:
	var t := AtlasTexture.new()
	t.atlas = load("res://art/hero_portraits.png")
	t.region = where
	return t


## The same battle with this hero at the head: whoever carried the standard makes room, and the commands are the hero's.
func lead(battle: BattleDef) -> BattleDef:
	var b: BattleDef = battle.duplicate()
	b.hero = self
	b.rules = battle.rules.duplicate()
	b.rules.powers = powers
	var army: Array[RegimentPlacement] = []
	for p in battle.army:
		var q := p
		if p.def.role == RegimentDef.Role.COMMANDER:
			q = p.duplicate()
			q.def = guard
			q.files = 0
		army.append(q)
	b.army = army
	return b


func problems() -> PackedStringArray:
	var out := PackedStringArray()
	if id == &"" or title == "" or faction == "" or text == "": out.append("no id, title, faction or text")
	if guard == null or guard.role != RegimentDef.Role.COMMANDER or guard.leader_health <= 0.0: out.append("the guard has no leader")
	if powers.size() != Commander.POWERS.size(): out.append("%d commands for %d keys" % [powers.size(), Commander.POWERS.size()])
	for p in powers: if p == null or not p.problems().is_empty(): out.append("a command is incomplete")
	if gift == null: out.append("no gift")
	if start.size() < 3 or recruits.size() < 3: out.append("too few regiments")
	return out
