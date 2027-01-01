@tool
class_name ScoutingParameter
extends Resource

@export var token: StringName
@export var skill: SkillDefinition
@export var effect_key: StringName
@export var parameter := SkillEffect.Parameter.AMOUNT

func validate() -> PackedStringArray:
	if token.is_empty() or skill == null: return PackedStringArray(["scouting requires token and skill"])
	var effect := skill.find_effect(effect_key)
	if effect == null or not effect.parameters().has(parameter):
		return PackedStringArray(["scouting references an unknown effect key/parameter"])
	return PackedStringArray()

func evaluate(multiplier: float) -> float:
	var copy := skill.private_copy()
	copy.scale_enemy(multiplier,{})
	var effect := copy.find_effect(effect_key)
	return float(effect.parameters()[parameter])
