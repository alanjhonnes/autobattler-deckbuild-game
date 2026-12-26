class_name ProfessionDefinition
extends Resource

const Passive = preload("res://combat/definitions/passive_definition.gd")
@export var passive: Passive
@export var id: StringName
@export var title: String
@export var default_weapon: WeaponDefinition
@export var weapons: Array[WeaponDefinition] = []

@export var attributes: PackedStringArray
