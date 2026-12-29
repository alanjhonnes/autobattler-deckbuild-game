extends ApplyStatusEffect

@export var duration_scaling: AttributeScaling
var duration := 0.0

func seconds() -> float:
	return duration if duration > 0 else status.duration

func lifetime() -> float:
	return seconds()

func scalable_values() -> Array[Value]:
	return [Value.new(seconds() if status else 0.0, duration_scaling, func(v: float): duration = v, Value.Unit.SECONDS,Value.Role.DURATION)]

func describe() -> String:
	var summary := status.modifier_summary()
	if not summary: summary = status.title
	var text := "Stance · %s for %.1fs. Replaces your active stance." % [summary, seconds()]
	if status.reactions and status.description: text += " " + status.description
	return text

func validate() -> PackedStringArray:
	var errors := super.validate()
	if not status or status.category != StatusDefinition.Category.STANCE:
		errors.append("Missing stance status")
	return errors
