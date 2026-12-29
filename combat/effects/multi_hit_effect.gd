class_name MultiHitEffect
extends SkillEffect

@export_range(1,64) var count := 2
@export var strike: SkillEffect

func children() -> Array[SkillEffect]:
	if strike: return [strike]
	return []

func resolve(context: EffectContext) -> void:
	for index in count:
		if not context.target_alive() or context.actor().health <= 0: break
		strike.resolve(context)

func validate() -> PackedStringArray:
	if count < 1 or count > 64 or not (strike is HitEffect or strike is DamageEffect):
		return PackedStringArray(["Invalid multi-hit count or strike"])
	var graph := SkillDefinition.new()
	graph.effects = [strike]
	for effect in graph.all_effects():
		if effect is MultiHitEffect: return PackedStringArray(["Nested multi-hit effect"])
	return PackedStringArray()

func describe() -> String:
	return "%d hits × %s" % [count,strike.describe()]

func describe_for(attack: float) -> String:
	return "%d hits × %s" % [count,strike.describe_for(attack)]

func preview_text(attack: float, modifiers: ActionExecutionModifiers) -> String:
	return "%d hits × %s" % [count,strike.preview_text(attack,modifiers)]

func scaling_description() -> PackedStringArray:
	return strike.scaling_description()
