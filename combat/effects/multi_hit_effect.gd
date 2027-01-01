@tool
class_name MultiHitEffect
extends SkillEffect

@export var hit_count_parameter := ScalableParameter.new(2)
var count: int:
	get: return roundi(hit_count_parameter.base)
	set(value): hit_count_parameter.base = value
@export var strike: SkillEffect

func scalable_values() -> Array[Value]:
	return [Value.new(hit_count_parameter, Value.Unit.COUNT, Value.Role.HITS)]

func children() -> Array[SkillEffect]:
	if strike: return [strike]
	return []

func resolve(context: EffectContext) -> void:
	var hits := clampi(hit_count_parameter.evaluate_int(context),0,64)
	for index in hits:
		if not context.target_alive() or context.actor().health <= 0: break
		strike.resolve(context)

func validate() -> PackedStringArray:
	var minimum := 0 if hit_count_parameter.formula else 1
	if hit_count_parameter.base < minimum or hit_count_parameter.base > 64 or not (strike is HitEffect or strike is DamageEffect):
		return PackedStringArray(["Invalid multi-hit count or strike"])
	var graph := SkillDefinition.new()
	graph.effects = [strike]
	for effect in graph.all_effects():
		if effect is MultiHitEffect: return PackedStringArray(["Nested multi-hit effect"])
	return super.validate()

func describe() -> String:
	return "%s hits × %s" % [str(count) + hit_count_parameter.rule_text(),strike.describe()]

func describe_for(attack: float) -> String:
	return "%s hits × %s" % [str(count) + hit_count_parameter.rule_text(),strike.describe_for(attack)]

func preview_text(attack: float, modifiers: ActionExecutionModifiers) -> String:
	return "%s hits × %s" % [str(count) + hit_count_parameter.rule_text(),strike.preview_text(attack,modifiers)]

func scaling_description() -> PackedStringArray:
	var parts := super.scaling_description()
	parts.append_array(strike.scaling_description())
	return parts
