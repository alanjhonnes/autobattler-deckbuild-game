class_name CombatantDefinition
extends Resource

@export var primary: ProfessionDefinition
@export var secondary: ProfessionDefinition
@export var id: StringName
## Persistent identity is assigned by the party, never derived from display text.
var instance_id: StringName
@export var weapon: WeaponDefinition
var equipment: WeaponDefinition:
	get: return weapon if weapon else (primary.default_weapon if primary else preload("res://content/weapons/unarmed.tres"))
@export var appearance: ActorProfile
@export var basic_visual: SkillVisual
var copy_ids: Array[StringName] = []
var ranks: Dictionary = {}
@export var title: String
@export var attack := 0
@export var max_health := 150
@export var max_energy := 50
@export var regeneration := 2.0
@export var max_adrenaline := 3
@export var attack_speed := 1.0
@export var cast_speed := 1.0
## Highest priority first. The basic attack is always evaluated last.
@export var priorities: Array[SkillRule] = []
@export var basic_attack: SkillDefinition
