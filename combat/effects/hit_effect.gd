@tool
class_name HitEffect
extends SkillEffect

@export var hit: SkillEffect
@export var on_damage_self: Array[SkillEffect] = []
@export var on_hit: Array[SkillEffect] = []

func resolve(context: EffectContext) -> void:
	var child := context.linked(null)
	child.snapshot_effects(on_hit)
	var recovery := context.linked(null,true) if on_damage_self else null
	if recovery: recovery.snapshot_effects(on_damage_self)
	var result := hit.resolve_hit(context)
	if not result or not result.landed or context.actor().health <= 0: return
	child.trigger_result = result
	for effect in on_hit:
		if not context.participants_alive(): break
		if effect.can_target(child.target()): effect.resolve(child)
	if result.amount > 0 and recovery:
		recovery.trigger_result = result
		for effect in on_damage_self:
			if recovery.target_alive() and effect.can_target(recovery.target()): effect.resolve(recovery)
	context.after_hit(result)

func scaling_description() -> PackedStringArray:
	var parts := hit.scaling_description()
	for effect in on_hit + on_damage_self: parts.append_array(effect.scaling_description())
	return parts

func describe() -> String:
	var parts := PackedStringArray([hit.describe()])
	for effect in on_hit: parts.append(effect.describe())
	_append_heals(parts)
	return " · ".join(parts)

func _append_heals(parts: PackedStringArray) -> void:
	for effect in on_damage_self:
		if effect is HealEffect and effect.basis == HealEffect.HealBasis.FLAT and not effect.amount_formula:
			parts.append("Heal self for %d HP on a damaging hit" % effect.amount)
		else:
			parts.append(effect.describe())

func describe_for(attack: float) -> String:
	var parts := PackedStringArray([hit.describe_for(attack)])
	for effect in on_hit: parts.append(effect.describe_for(attack))
	_append_heals(parts)
	return " · ".join(parts)

func preview_text(attack: float, modifiers: ActionExecutionModifiers) -> String:
	var parts := PackedStringArray([hit.preview_text(attack,modifiers)])
	for effect in on_hit: parts.append(effect.preview_text(attack,modifiers))
	for effect in on_damage_self: parts.append("On damage · " + effect.preview_text(attack,modifiers))
	return " · ".join(parts)

func glossary() -> String:
	var parts := PackedStringArray()
	for effect in on_hit: parts.append(effect.glossary())
	return "\n".join(parts)

func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if not hit or not hit.produces_hit(): errors.append("hit effect requires a damage producer")

	for effect in on_hit + on_damage_self:
		if not effect: errors.append("null on_hit effect")
	return errors


func children() -> Array[SkillEffect]:
	var result: Array[SkillEffect] = []
	if hit: result.append(hit)
	result.append_array(on_hit)
	result.append_array(on_damage_self)
	return result
