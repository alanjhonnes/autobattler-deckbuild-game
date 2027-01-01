@tool
class_name ApplyStatusEffect
extends SkillEffect

## Leave override off to inherit lasting types from the source.
@export var override_types := false
@export_flags("Attack", "Spell", "Stance", "Shout", "Signet", "Sigil", "Enhancement", "Imbuement", "Curse", "Enchantment", "Flash Enchantment", "Seal", "Buff") var status_types := 0

var amount_formula: EffectFormula:
	get: return potency_parameter.formula
	set(value): potency_parameter.formula = value

func formula() -> EffectFormula:
	return amount_formula

@export var status: StatusDefinition
@export var stack_count_parameter := ScalableParameter.new(1)
var stack_count: int:
	get: return roundi(stack_count_parameter.base)
	set(value): stack_count_parameter.base = value
@export var potency_parameter := ScalableParameter.new(0)
var potency: int:
	get: return roundi(potency_parameter.base)
	set(value): potency_parameter.base = value
@export var duration_parameter := ScalableParameter.new(-1)
var duration_override: float:
	get: return duration_parameter.base
	set(value): duration_parameter.base = value

func strength() -> int:
	return potency

func lifetime() -> float:
	return duration_override

func display_amount() -> int:
	return strength()

func tune(ranks: Dictionary, seen := {}) -> void:
	# A shared -1 is a lookup on this particular status, not a shared number.
	# Copy just the container so shared formula terms still tune exactly once.
	if duration_parameter.base == -1 and duration_parameter.scaling:
		duration_parameter = duration_parameter.duplicate() as ScalableParameter
	super.tune(ranks,seen)

func potency_binding() -> Value:
	return Value.new(potency_parameter, Value.Unit.COUNT, Value.Role.POTENCY)

func scalable_values() -> Array[Value]:
	var values: Array[Value] = [potency_binding(),
		Value.new(duration_parameter, Value.Unit.SECONDS, Value.Role.DURATION, status.duration if status else 0.0),
		Value.new(stack_count_parameter, Value.Unit.COUNT, Value.Role.STACKS)]
	if status: values.append_array(status.scalable_values())
	return values

func validate() -> PackedStringArray:
	var errors := super.validate()
	if not status or strength() < 0: errors.append("Invalid status or potency")
	if stack_count_parameter.base > MAX_APPLICATIONS or stack_count_parameter.base < 0 or (stack_count == 0 and not stack_count_parameter.formula):
		errors.append("Invalid stack count")
	var seconds := lifetime()
	if not is_finite(seconds) or (seconds < 0 and seconds != -1):
		errors.append("Invalid duration")
	if seconds == 0 and not duration_parameter.formula:
		errors.append("Explicit duration must be positive")
	return errors

func gameplay_tags() -> Array[StringName]:
	var tags: Array[StringName] = []
	if status:
		for behavior in status.behaviors:
			tags.append_array(behavior.gameplay_tags())
		# Delayed healing runs in a separate context without action modifiers.
		for rule in status.reactions:
			for payload in SkillDefinition.collect_effects(rule.effects):
				if payload is HealEffect:
					tags.append(&"delayed_healing")
					return tags
	return tags


func links() -> Array[Relationship]:
	if not status: return []
	return [Relationship.new(Relation.PRODUCES,status)]

const MAX_APPLICATIONS := 256

func resolve(context: EffectContext) -> void:
	apply_stacks(context)

func apply_stacks(context: EffectContext, replacing: StatusInstance = null) -> void:
	var count := stack_count_parameter.evaluate(context)
	if not is_finite(count): return
	var stacks := stack_count_parameter.integer(clampf(count,0,MAX_APPLICATIONS))
	if stacks <= 0: return
	# Conversion evaluates against the intact source and exchanges exactly one stack.
	if replacing: stacks = 1
	var seconds := lifetime()
	if duration_parameter.formula:
		seconds = duration_parameter.evaluate(context,seconds if seconds >= 0 else status.duration)
		if seconds <= 0: return
	var amount := application_amount(context)
	var first: BattleEvent
	for i in stacks:
		if not context.participants_alive(): break
		var result := context.apply_status(status,amount,seconds,null,amount_formula != null,replacing,status_types if override_types else -1)
		if not result.applied: break
		if not first: first = result.event
		first.stacks_applied += 1


func application_amount(context: EffectContext) -> float:
	return potency_parameter.evaluate(context)

func formula_text() -> String:
	var policy := status.stacking_text() if status else ""
	var text := " · " + policy if policy else ""
	if amount_formula: text += " (potency %s%s)" % [potency_parameter.base,potency_parameter.rule_text()]
	if stack_count_parameter.formula: text += " (stacks: %s%s)" % [stack_count_parameter.base,stack_count_parameter.rule_text()]
	if duration_parameter.formula:
		var base := lifetime() if lifetime() >= 0 else status.duration
		text += " (duration: %ss%s)" % [base,duration_parameter.rule_text()]
	return text

func describe() -> String:
	var seconds := lifetime() if lifetime() >= 0 else status.duration
	var time := String.num(seconds,2).trim_suffix(".0")
	if status.category in [StatusDefinition.Category.BUFF,StatusDefinition.Category.CURSE,StatusDefinition.Category.STANCE] and status.description and not status.description.contains("{potency}"):
		return "%s for %ss. %s" % [status.title, time, status.description]
	if status.stuns: return "Stun for %ss" % time + formula_text()
	var label := status.title if (stack_count == 1 and not stack_count_parameter.scaling) or stack_count_parameter.formula else "%d × %s" % [stack_count,status.title]
	var modifiers := status.multiplier_summary(1)
	if status.category == StatusDefinition.Category.AILMENT and modifiers:
		return "%s for %ss (%s per stack)" % [label,time,modifiers] + formula_text()
	if status.category == StatusDefinition.Category.AILMENT and seconds > 0:
		var damage := " (%d/s per stack)" % strength() if strength() and not amount_formula and status.behaviors.any(func(b): return b is PeriodicDamageBehavior) else ""
		return "%s for %ss%s" % [label,time,damage] + formula_text()
	return "Apply " + label + formula_text()


func preview_text(_attack: float, modifiers: ActionExecutionModifiers) -> String:
	var amount := modifiers.magnitude(EmpowermentModifier.Stat.POTENCY,strength())
	if amount_formula or strength() <= 0 or amount == strength(): return describe()
	var projected := duplicate(true) as ApplyStatusEffect
	projected.set_strength(amount)
	return projected.describe()

func set_strength(value: int) -> void:
	potency = value

func parameters() -> Dictionary:
	return {Parameter.AMOUNT:strength(), Parameter.SECONDS:lifetime() if lifetime() >= 0 else status.duration, Parameter.STACKS:stack_count}

func referenced_statuses() -> Array[StatusDefinition]:
	return [status]
