@tool
class_name WeaponDefinition
extends Resource

const Modifier = preload("res://combat/definitions/stat_modifier.gd")
@export var stat_modifiers: Array[Modifier] = []

enum Shape { SWORD, BOW, SCEPTER, HAMMER, STAFF, WAND, NONE }
@export var id: StringName
@export var title: String
@export var attack_damage := 1
@export_range(0.1, 10.0) var attack_time := 1.6
@export var shape := Shape.SWORD
@export var ranged := false
@export var tip := Vector2(19, -34)
@export var visual: SkillVisual


func attack_summary() -> String:
	var wielder := CombatantDefinition.new()
	wielder.weapon = self
	return CombatantState.Stats.new(wielder).attack_summary()


func validate() -> PackedStringArray:
	var errors := Modifier.validate_all(stat_modifiers)
	if attack_damage <= 0: errors.append("attack_damage must be positive")
	if not is_finite(attack_time) or attack_time <= 0: errors.append("attack_time must be positive")
	if not visual: errors.append("missing visual profile")
	else: errors.append_array(visual.validate())
	if shape < 0 or shape >= Shape.size(): errors.append("unknown weapon shape")
	return errors
