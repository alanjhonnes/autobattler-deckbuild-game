class_name BattleContext
extends RefCounted

## Effects can select recipients without owning the clock, roster or simulation.
var _battle: WeakRef

func _init(state: BattleState) -> void:
	_battle = weakref(state)

func unit(id: int) -> CombatantState:
	var state: BattleState = _battle.get_ref()
	return state.units[id] if state and id >= 0 and id < state.units.size() else null

func recipients(selector: TargetSelector, actor: CombatantState, anchor: CombatantState, allies: bool) -> Array[int]:
	return selector.collect(_battle.get_ref(),actor,anchor,allies)

func living(hostile: bool, rear_only := false) -> Array[int]:
	var ids: Array[int] = []
	var state: BattleState = _battle.get_ref()
	if state:
		for member in state.units:
			if member.hostile == hostile and member.health > 0 and (not rear_only or member.rear):
				ids.append(member.id)
	return ids
