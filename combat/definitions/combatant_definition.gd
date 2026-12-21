class_name CombatantDefinition
extends Resource

@export var primary: ProfessionDefinition
@export var secondary: ProfessionDefinition
## Default to the primary weapon for standalone authored encounters.
var equipped_weapon: String:
	get:
		return equipped_weapon if equipped_weapon or not primary else primary.weapon
var ranks: Dictionary = {}
@export var title: String
@export var attack := 0
@export var max_health := 150
@export var max_energy := 50
@export var regeneration := 2.0
@export var max_adrenaline := 3
@export var weapon_time := 1.6
@export var attack_speed := 1.0
@export var cast_speed := 1.0
## Highest priority first. The basic attack is always evaluated last.
@export var priorities: Array[SkillRule] = []
@export var basic_attack: SkillDefinition
