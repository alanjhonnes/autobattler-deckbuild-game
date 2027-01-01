@tool
extends RefCounted

## Registration follows the selected inputs. The editor still stores and
## indexes other inputs, and visual discovery keeps its full reference list.
static func reads(node: Resource, field: StringName) -> bool:
	if node is CombatCondition:
		if field == &"value": return node.test < CombatCondition.Test.ALL
		if field == &"children": return node.test >= CombatCondition.Test.ALL
	elif node is CombatValue:
		if field == &"query": return node.field == CombatValue.Field.QUERY
		if field == &"status": return node.field in [CombatValue.Field.STACKS,CombatValue.Field.SHORTEST,CombatValue.Field.LONGEST]
	elif node is TargetRanking:
		if field == &"query": return node.kind in [TargetRanking.Kind.HIGHEST_QUERY,TargetRanking.Kind.LOWEST_QUERY]
		if field == &"status": return node.kind == TargetRanking.Kind.MISSING_STATUS
	elif node is ConditionalEffect:
		if field == &"condition": return node.check == ConditionalEffect.Check.CONDITION
		if field == &"status": return node.check in [ConditionalEffect.Check.PRIOR_STACKS,ConditionalEffect.Check.PRIOR_ABSENT]
	elif node is ConsumeStatusEffect and field == &"query":
		return not node.triggering_only
	elif node is TriggeredReaction and field == &"status":
		return node.trigger == CombatReaction.Hook.STATUS_ENDED or TriggeredReaction.Condition.PRESENT in node.conditions or TriggeredReaction.Condition.ABSENT in node.conditions or TriggeredReaction.Condition.CONSUMED in node.conditions
	return true

static func value_status(value: CombatValue) -> StatusDefinition:
	if reads(value,&"query"): return value.query.status if value.query else null
	return value.status if reads(value,&"status") else null

static func condition_statuses(condition: CombatCondition, ancestors := []) -> Array[StatusDefinition]:
	var result: Array[StatusDefinition] = []
	if not condition or condition in ancestors: return result
	if reads(condition,&"value"):
		if condition.value:
			var status := value_status(condition.value)
			if status: result.append(status)
	else:
		for child in condition.children:
			if child is CombatCondition: result.append_array(condition_statuses(child,ancestors + [condition]))
	return result

static func effect_statuses(effect: SkillEffect) -> Array[StatusDefinition]:
	var result: Array[StatusDefinition] = []
	if effect is ConditionalEffect:
		if reads(effect,&"condition"): result = condition_statuses(effect.condition)
		elif reads(effect,&"status") and effect.status: result.append(effect.status)
	elif effect is ConsumeStatusEffect:
		if reads(effect,&"query"): result.assign(effect.referenced_statuses())
	elif effect is TargetedEffect:
		result = condition_statuses(effect.condition)
	elif effect is HealEffect:
		result = condition_statuses(effect.bonus_condition)
	else:
		result.assign(effect.referenced_statuses())
	for binding in effect.scalable_values():
		result.append_array(binding.parameter.dependencies())
	return result
