class_name BoonDef
extends Resource
## Something the army keeps until the run ends. It changes numbers of regiments, or of the rules of battle.

@export var id: StringName
@export var title := ""
## One line for the player.
@export var text := ""
## Who gets it. Empty: everybody.
@export var roles: Array[RegimentDef.Role]
## Names of numbers in RegimentDef, and what they are multiplied with or raised by.
@export var multiply: Dictionary[StringName, float]
@export var add: Dictionary[StringName, float]
## The same for numbers in RulesDef.
@export var rules_multiply: Dictionary[StringName, float]
## Share of the fallen that comes back after a level, on top of the usual one.
@export var heal := 0.0
## How often it can be taken in one run.
@export var most := 2


func suits(def: RegimentDef) -> bool:
	return roles.is_empty() or def.role in roles


func change(def: RegimentDef) -> void:
	if not suits(def): return
	for key in multiply: def.set(key, def.get(key) * multiply[key])
	for key in add: def.set(key, def.get(key) + add[key])


func problems() -> PackedStringArray:
	var out := PackedStringArray()
	if id == &"" or title == "" or text == "": out.append("no id, title or text")
	var regiment := RegimentDef.new()
	var rules := RulesDef.new()
	for key: StringName in multiply.keys() + add.keys(): if not regiment.get(key) is float: out.append("RegimentDef has no number %s" % key)
	for key: StringName in rules_multiply: if not rules.get(key) is float: out.append("RulesDef has no number %s" % key)
	if multiply.is_empty() and add.is_empty() and rules_multiply.is_empty() and heal <= 0.0: out.append("it does nothing")
	return out
