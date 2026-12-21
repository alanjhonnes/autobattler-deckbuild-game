class_name ProfessionDefinition
extends Resource

@export var title: String
@export var weapon: String
@export_range(0.1, 10.0) var weapon_time := 1.6
@export var attributes: PackedStringArray
