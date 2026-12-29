class_name ApplyStatusEffect
extends SkillEffect

@export var amount_formula: EffectFormula

func formula() -> EffectFormula:
	return amount_formula

@export var status: StatusDefinition
@export var stack_count := 1
@export var potency := 0
@export var duration_override := -1.0
@export var potency_scaling: AttributeScaling
@export var seconds_scaling: AttributeScaling
@export var count_scaling: AttributeScaling

func strength() -> int:
	return potency

func lifetime() -> float:
	return duration_override

func display_amount() -> int:
	return strength()

func scalable_values() -> Array[Value]:
	return [Value.new(potency,potency_scaling,func(v: float): potency = roundi(v)),
		Value.new(duration_override if duration_override >= 0 or not status else status.duration,seconds_scaling,func(v: float): duration_override = v,Value.Unit.SECONDS,Value.Role.DURATION),
		Value.new(stack_count,count_scaling,func(v: float): stack_count = roundi(v),Value.Unit.COUNT,Value.Role.STACKS)]

func validate() -> PackedStringArray:
	var errors := super.validate()
	if not status or stack_count < 1 or strength() < 0 or not is_finite(lifetime()) or (lifetime() != -1 and lifetime() <= 0):
		errors.append("Invalid status, potency, duration or stack count")
	if status and status.stuns and lifetime() == 0: errors.append("Stun duration must be positive")
	return errors

func gameplay_tags() -> Array[StringName]:
	var tags: Array[StringName] = []
	if status:
		if status.category == StatusDefinition.Category.STANCE: tags.append(GameplayTag.STANCE)
		for behavior in status.behaviors:
			tags.append_array(behavior.gameplay_tags())
		for rule in status.reactions:
			for payload in rule.effects:
				if payload is HealEffect: tags.append(GameplayTag.HEALING)
	return tags


func links() -> Array[Relationship]:
	if not status: return []
	return [Relationship.new(Relation.PRODUCES,status)]

func resolve(context: EffectContext) -> void:
	var amount := roundi(scaled(strength(),context))
	for i in stack_count:
		if not context.target_alive(): break
		context.apply_status(status,amount,lifetime())


func describe() -> String:
	var seconds := lifetime() if lifetime() >= 0 else status.duration
	var time := String.num(seconds,2).trim_suffix(".0")
	if status.stuns: return "Stun for %ss" % time
	var label := status.title if stack_count == 1 else "%d × %s" % [stack_count,status.title]
	var modifiers := status.multiplier_summary(1)
	if status.category == StatusDefinition.Category.AILMENT and modifiers:
		return "%s for %ss (%s per stack)" % [label,time,modifiers]
	if status.category == StatusDefinition.Category.AILMENT and seconds > 0:
		var damage := " (%d/s per stack)" % strength() if strength() and status.behaviors.any(func(b): return b is PeriodicDamageBehavior) else ""
		return "%s for %ss%s" % [label,time,damage] + formula_text()
	return "Apply " + label + formula_text()


func preview_text(_attack: float, modifiers: ActionExecutionModifiers) -> String:
	var amount := modifiers.magnitude(EmpowermentModifier.Stat.POTENCY,strength())
	if strength() <= 0 or amount == strength(): return describe()
	var projected := duplicate() as ApplyStatusEffect
	projected.set_strength(amount)
	return projected.describe()

func set_strength(value: int) -> void:
	potency = value

func parameters() -> Dictionary:
	return {Parameter.AMOUNT:strength(), Parameter.SECONDS:lifetime() if lifetime() >= 0 else status.duration, Parameter.STACKS:stack_count}

func referenced_statuses() -> Array[StatusDefinition]:
	return [status]
