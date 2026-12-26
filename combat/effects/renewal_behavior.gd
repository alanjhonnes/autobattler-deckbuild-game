extends StatusBehavior

func action_resolved(context: EffectContext, status: StatusInstance, action: ActiveAction) -> void:
	if action.skill.id == status.definition.id or action.skill.energy_cost == 0:
		return
	context.heal_actor(roundi(action.skill.energy_cost * status.potency / 100.0), status)
