@tool
class_name StatusBehavior
extends Resource

## Custom scripts can narrow the hook set without changing their callback.
func listens_to(_hook: CombatReaction.Hook) -> bool:
	return true

## Owner can be the attacker or defender. Context operations keep their original targets.
func react(hook: CombatReaction.Hook, context: EffectContext, status: StatusInstance, _owner_id: int, result: Variant) -> void:
	if hook == CombatReaction.Hook.ACTION_RESOLVED:
		action_resolved(context, status, result)

func action_resolved(_context: EffectContext, _status: StatusInstance, _action: ActiveAction) -> void:
	pass

func tick(_context: EffectContext, _status: StatusInstance) -> void:
	pass

func mitigate(_context: EffectContext, _status: StatusInstance, _result: HitResult, _remaining: int) -> int:
	return 0


func gameplay_tags() -> Array[StringName]:
	return []

func validate() -> PackedStringArray:
	return PackedStringArray()
