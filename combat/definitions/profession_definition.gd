class_name ProfessionDefinition
extends Resource

@export var id: StringName
@export var title: String
@export var default_weapon: WeaponDefinition
@export var weapons: Array[WeaponDefinition] = []

@export var attributes: PackedStringArray
