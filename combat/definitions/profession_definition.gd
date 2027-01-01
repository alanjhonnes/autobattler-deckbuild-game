@tool
class_name ProfessionDefinition
extends Resource

const Passive = preload("res://combat/definitions/passive_definition.gd")
@export var passive: Passive
@export var additional_passives: Array[Passive] = []
@export var id: StringName
@export var title: String
@export var default_weapon: WeaponDefinition
@export var weapons: Array[WeaponDefinition] = []

@export var attributes: PackedStringArray

func passives() -> Array[Passive]:
	var choices: Array[Passive] = [passive]
	choices.append_array(additional_passives)
	return choices

func find_passive(key: StringName) -> Passive:
	for choice in passives():
		if choice and choice.id == key: return choice
	return null
