class_name MitigationBehavior
extends StatusBehavior

@export var consume := false

func mitigate(context: EffectContext, status: StatusInstance, event: BattleEvent, remaining: int) -> int:
	var blocked := mini(status.potency, remaining)
	# Preserve historical aggregate fields while recording extensible attribution.
	if consume:
		if remaining <= 0: return 0
		event.guard_blocked += blocked
		event.guard_used = true
		context.remove_status(status)
	else:
		event.protection_source = status.source_id
	event.mitigations.append({"status_id": status.definition.id, "status_title": status.definition.title, "consumed": consume, "source_id": status.source_id, "amount": blocked})
	return blocked
