extends ApplyStatusEffect

@export var duration_scaling: AttributeScaling
@export var bonus_text: String
var duration := 0.0

func seconds() -> float:
	return duration if duration > 0 else status.duration

func resolve(context: EffectContext) -> void:
	context.apply_status(status, 0, seconds())

func scalable_values() -> Array[Value]:
	return [Value.new(seconds() if status else 0.0, duration_scaling, func(v: float): duration = v, Value.Unit.SECONDS)]

func describe() -> String:
	return "Stance · %s for %.1fs. Replaces your active stance." % [bonus_text, seconds()]

func validate() -> PackedStringArray:
	var errors := super.validate()
	if not status or status.category != StatusDefinition.Category.STANCE:
		errors.append("Missing stance status")
	if not duration_scaling:
		errors.append("Invalid stance duration scaling")
	return errors
