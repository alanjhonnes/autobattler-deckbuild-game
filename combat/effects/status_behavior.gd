class_name StatusBehavior
extends Resource

func tick(_context: EffectContext, _status: StatusInstance) -> void:
	pass

func mitigate(_context: EffectContext, _status: StatusInstance, _event: BattleEvent, _remaining: int) -> int:
	return 0


func validate() -> PackedStringArray:
	return PackedStringArray()
