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


func scalable_values() -> Array[Value]:
	return [Value.new(damage_per_second, damage_per_second_scaling, func(v: float): damage_per_second = roundi(v))]

func validate() -> PackedStringArray:
	var errors := super.validate()
	if damage_per_second < 0 or seconds <= 0: errors.append("invalid periodic damage parameter")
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
