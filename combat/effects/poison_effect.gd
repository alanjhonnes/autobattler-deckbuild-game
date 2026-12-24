class_name PoisonEffect
extends SkillEffect

@export var status: StatusDefinition = preload("res://content/statuses/poison.tres")

@export_range(1, 100) var damage_per_second := 3
@export_range(1, 60) var seconds := 5
@export var damage_per_second_scaling: AttributeScaling


func resolve(context: EffectContext) -> void:
	context.apply_status(status, damage_per_second, seconds)


func relationships() -> Dictionary:
	return {&"produces": status.id}


func tune(ranks: Dictionary) -> void:
	if damage_per_second_scaling: damage_per_second = damage_per_second_scaling.apply(damage_per_second, ranks)


func scaling_description() -> PackedStringArray:
	var parts := PackedStringArray()
	if damage_per_second_scaling: parts.append(damage_per_second_scaling.describe(damage_per_second))
	return parts


func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if damage_per_second < 0 or seconds <= 0: errors.append("invalid poison parameter")
	if damage_per_second_scaling and not damage_per_second_scaling.valid(): errors.append("invalid damage_per_second scaling")
	return errors


func scale_enemy(multiplier: float) -> void:
	damage_per_second = roundi(damage_per_second * multiplier)


func describe() -> String:
	return "%d/s for %ds" % [damage_per_second, seconds]


func glossary() -> String:
	if status.stacking == StatusDefinition.Stacking.REFRESH:
		return "%s deals %d damage per second for %d seconds. Reapplying refreshes the duration." % [status.title, damage_per_second, seconds]
	return "%s deals %d damage per second for %d seconds per stack." % [status.title, damage_per_second, seconds]


func parameters() -> Dictionary:
	return {Parameter.DAMAGE_PER_SECOND: damage_per_second, Parameter.SECONDS: seconds}


func referenced_statuses() -> Array[StatusDefinition]:
	return [status]


func scaling_rules() -> Array[AttributeScaling]:
	var result: Array[AttributeScaling] = []
	if damage_per_second_scaling: result.append(damage_per_second_scaling)
	return result
