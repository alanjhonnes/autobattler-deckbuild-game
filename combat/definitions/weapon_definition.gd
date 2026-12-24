class_name WeaponDefinition
extends Resource

enum Shape { SWORD, BOW, SCEPTER, HAMMER, STAFF, WAND, NONE }
@export var id: StringName
@export var title: String
@export_range(0.1, 10.0) var attack_time := 1.6
@export var shape := Shape.SWORD
@export var ranged := false
@export var tip := Vector2(19, -34)
@export var visual: SkillVisual


func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if not is_finite(attack_time) or attack_time <= 0: errors.append("attack_time must be positive")
	if not visual: errors.append("missing visual profile")
	if shape < 0 or shape >= Shape.size(): errors.append("unknown weapon shape")
	return errors
