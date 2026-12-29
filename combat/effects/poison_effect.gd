class_name PoisonEffect
extends ApplyStatusEffect

func _init() -> void:
	status = preload("res://content/statuses/poison.tres")
	potency = 3
	duration_override = 5

var damage_per_second: int:
	get: return roundi(potency_parameter.base)
	set(value): potency_parameter.base = value
var seconds: float:
	get: return duration_parameter.base
	set(value): duration_parameter.base = value


func set_strength(value: int) -> void:
	damage_per_second = value

func strength() -> int:
	return damage_per_second

func lifetime() -> float:
	return seconds

func potency_binding() -> Value:
	return Value.new(potency_parameter, Value.Unit.COUNT, Value.Role.RATE)

func validate() -> PackedStringArray:
	var errors := super.validate()
	if damage_per_second < 0 or seconds <= 0: errors.append("invalid periodic damage parameter")
	return errors


func scale_enemy(multiplier: float) -> void:
	damage_per_second = roundi(damage_per_second * multiplier)


func describe() -> String:
	var prefix := "%d × %s " % [stack_count,status.title] if stack_count > 1 else ""
	return prefix + "%d/s for %ds" % [damage_per_second, seconds] + formula_text()


func glossary() -> String:
	if status.stacking_text():
		return "%s deals %d damage per second for %d seconds. %s" % [status.title,damage_per_second,seconds,status.stacking_text()]
	if status.stacking == StatusDefinition.Stacking.REFRESH:
		return "%s deals %d damage per second for %d seconds. Reapplying refreshes the duration." % [status.title, damage_per_second, seconds]
	return "%s deals %d damage per second for %d seconds per stack." % [status.title, damage_per_second, seconds]


func parameters() -> Dictionary:
	return {Parameter.DAMAGE_PER_SECOND: damage_per_second, Parameter.SECONDS: seconds}
