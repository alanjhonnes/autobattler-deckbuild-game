class_name EmpowermentRuntime
extends RefCounted

## Grants use the status clock, source identity, persistence and invalidation path.
static func preview(actor: CombatantState, tags: Array[StringName], basic: bool) -> ActionExecutionModifiers:
	var modifiers := ActionExecutionModifiers.new()
	for instance in actor.status_index.empowerments():
		if instance is EmpowermentState and instance.uses > 0 and instance.definition.matches(tags,basic):
			modifiers.include(instance)
	return modifiers

static func consume(actor: CombatantState, action: ActiveAction, context: EffectContext) -> void:
	if action.modifiers.matches.is_empty(): return
	for grant in actor.status_index.category(StatusDefinition.Category.EMPOWERMENT):
		if not grant is EmpowermentState or not actor.status_index.contains(grant): continue
		if action.modifiers.matches.get(grant.definition.id,-1) != grant.version: continue
		grant.uses -= 1
		if grant.uses == 0:
			actor.remove_instance(grant,StatusInstance.EndReason.CONSUMED)
		else:
			actor.stats.status_changed(grant.definition)
		context.consumed(grant)
		if grant.uses == 0: context.status_ended(actor,grant)
