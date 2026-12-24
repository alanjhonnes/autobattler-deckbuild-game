@abstract
class_name SkillEffect
extends Resource

@export var key: StringName
enum Parameter { AMOUNT, BONUS, REDUCTION, STACKS, DAMAGE_PER_SECOND, SECONDS }

@abstract func resolve(context: EffectContext) -> void


func can_target(_target: CombatantState) -> bool:
	return true


func relationships() -> Dictionary:
	return {}



func tune(_ranks: Dictionary) -> void:
	pass

func scale_level(_levels: int) -> void:
	pass

func scale_enemy(_multiplier: float) -> void:
	pass

func scaling_description() -> PackedStringArray:
	return PackedStringArray()

func validate() -> PackedStringArray:
	return PackedStringArray()

func describe() -> String:
	return ""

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
	return []
