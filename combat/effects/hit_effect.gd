class_name HitEffect
extends SkillEffect

@export var hit: SkillEffect
@export var on_hit: Array[SkillEffect] = []

func resolve(context: EffectContext) -> void:
	context.last_hit = null
	hit.resolve(context)
	if context.last_hit and context.last_hit.landed and context.target_alive():
		for effect in on_hit:
			if not context.target_alive(): break
			effect.resolve(context)

func relationships() -> Dictionary:
	var result := hit.relationships().duplicate()
	for effect in on_hit: result.merge(effect.relationships())
	return result

func scaling_description() -> PackedStringArray:
	var parts := hit.scaling_description()
	for effect in on_hit: parts.append_array(effect.scaling_description())
	return parts

func describe() -> String:
	var parts := PackedStringArray([hit.describe()])
	for effect in on_hit: parts.append(effect.describe())
	return " · ".join(parts)

func describe_for(attack: float) -> String:
	var parts := PackedStringArray([hit.describe_for(attack)])
	for effect in on_hit: parts.append(effect.describe_for(attack))
	return " · ".join(parts)

func glossary() -> String:
	var parts := PackedStringArray()
	for effect in on_hit: parts.append(effect.glossary())
	return "\n".join(parts)

func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if not hit: errors.append("hit effect requires a hit")
	
	for effect in on_hit:
		if not effect: errors.append("null on_hit effect")
	return errors


func children() -> Array[SkillEffect]:
	var result: Array[SkillEffect] = []
	if hit: result.append(hit)
	result.append_array(on_hit)
	return result
