@abstract
class_name SkillEffect
extends Resource

@export var key: StringName
enum Parameter { AMOUNT, BONUS, REDUCTION, STACKS, DAMAGE_PER_SECOND, SECONDS, WEAPON_PERCENT, BONUS_PERCENT }

@abstract func resolve(context: EffectContext) -> void


func can_target(_target: CombatantState) -> bool:
	return true


func relationships() -> Dictionary:
	return {}



const Value = preload("res://combat/definitions/scalable_value.gd")

func scalable_values() -> Array[Value]:
	return []

func tune(ranks: Dictionary) -> void:
	for value in scalable_values():
		value.tune(ranks)

func scale_enemy(_multiplier: float) -> void:
	pass

func scaling_description() -> PackedStringArray:
	return Value.descriptions(scalable_values())

func validate() -> PackedStringArray:
	return Value.errors(scalable_values())

func describe() -> String:
	return ""

func describe_for(_attack: float) -> String:
	return describe()

func glossary() -> String:
	return ""



func children() -> Array[SkillEffect]:
	return []

func parameters() -> Dictionary:
	return {}

func referenced_statuses() -> Array[StatusDefinition]:
	return []


func target_rejection(target: CombatantState) -> String:
	return "" if can_target(target) else "Invalid target"

func scaling_rules() -> Array[AttributeScaling]:
	return Value.rules(scalable_values())
