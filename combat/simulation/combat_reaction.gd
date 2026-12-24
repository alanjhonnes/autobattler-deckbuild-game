class_name CombatReaction
extends RefCounted

## A synchronous simulation extension, never a subscriber to presentation events.
enum Hook { ACTION_RESOLVED, HIT_ATTEMPT, HIT_RESOLVED, BUFF_APPLIED }
func react(_hook: Hook, _context: EffectContext, _result: Variant) -> void:
	pass
