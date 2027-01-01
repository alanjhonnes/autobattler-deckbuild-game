@tool
class_name EncounterDefinition
extends Resource

@export var id: StringName
@export var loadout: LoadoutPolicy
@export var level_offset := 0
var block_seed := ""
var enemy_level := 1
var opening_focus := -1
@export var title: String
@export_multiline var scouting: String
@export var scouting_parameters: Array[ScoutingParameter] = []

func preview(at_level: int) -> String:
	var table = load("res://content/progression.tres")
	var multiplier: float = table.damage_factor(clampi(at_level + level_offset, 1, table.max_level))
	var values := {}
	for reference in scouting_parameters:
		values[reference.token] = roundi(reference.evaluate(multiplier))
	return scouting.format(values)


func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	var tokens := {}
	for reference in scouting_parameters:
		if not reference:
			errors.append("null scouting parameter")
			continue
		errors.append_array(reference.validate())
		if tokens.has(reference.token): errors.append("duplicate scouting token")
		tokens[reference.token] = true
	if party.is_empty() or enemies.is_empty(): errors.append("encounter requires both teams")
	return errors


func enemy_name(index: int) -> String:
	var enemy := enemies[index]
	if enemies.count(enemy) == 1:
		return enemy.title
	return enemy.title + " " + str(enemies.slice(0,index+1).count(enemy))


## Slot order is front first, followed by the rear slots.
@export var party: Array[CombatantDefinition] = []
@export var enemies: Array[CombatantDefinition] = []
