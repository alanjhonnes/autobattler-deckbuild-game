extends ApplyStatusEffect

@export var percent := false
@export var scaling: AttributeScaling
@export var description: String

func scalable_values() -> Array[Value]:
	return [Value.new(potency, scaling, func(v: float): potency = roundi(v), Value.Unit.PERCENT if percent else Value.Unit.COUNT, Value.Role.HEALING)]

func validate() -> PackedStringArray:
	var errors := super.validate()
	if not scaling: errors.append("Missing potency scaling")
	return errors

func describe() -> String:
	return description % [potency, status.duration]
