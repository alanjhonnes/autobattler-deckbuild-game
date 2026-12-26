extends ApplyStatusEffect

@export var potency: int
@export var scaling: AttributeScaling
@export var description: String

func resolve(context: EffectContext) -> void:
	context.apply_status(status, potency)

func scalable_values() -> Array[Value]:
	return [Value.new(potency, scaling, func(v: float): potency = roundi(v))]

func validate() -> PackedStringArray:
	var errors := super.validate()
	if not scaling: errors.append("Missing potency scaling")
	return errors

func describe() -> String:
	return description % [potency, status.duration]
