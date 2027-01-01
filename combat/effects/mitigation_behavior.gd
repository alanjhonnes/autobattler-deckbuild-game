@tool
class_name MitigationBehavior
extends StatusBehavior

func listens_to(_hook: CombatReaction.Hook) -> bool:
	return false

@export var consume := false

func mitigate(context: EffectContext, status: StatusInstance, result: HitResult, remaining: int) -> int:
	var blocked := clampi(status.potency, 0, remaining)
	# Preserve historical aggregate fields while recording extensible attribution.
	if consume:
		if remaining <= 0: return 0
		result.guard_blocked += blocked
		result.guard_used = true
		context.remove_status(status,StatusInstance.EndReason.DEPLETED)
	else:
		result.protection_source = status.source_id
	result.mitigations.append({"status_id": status.definition.id, "status_title": status.definition.title, "consumed": consume, "source_id": status.source_id, "amount": blocked})
	return blocked
