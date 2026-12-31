class_name BattleContext
extends RefCounted

## Effects can select recipients without owning the clock, roster or simulation.
var _battle: WeakRef

## Bound churn even when reactions remove a stack and immediately add another.
const MAX_STACKS_PER_TICK := 4096
var _stack_tick := -1
var _stack_applications := 0

func stack_available() -> bool:
	var state: BattleState = _battle.get_ref()
	if not state: return false
	if state.tick != _stack_tick:
		_stack_tick = state.tick
		_stack_applications = 0
	return _stack_applications < MAX_STACKS_PER_TICK

func reserve_stack() -> bool:
	if not stack_available(): return false
	_stack_applications += 1
	return true

func _init(state: BattleState) -> void:
	_battle = weakref(state)

func unit(id: int) -> CombatantState:
	var state: BattleState = _battle.get_ref()
	return state.units[id] if state and id >= 0 and id < state.units.size() else null

func recipients(selector: TargetSelector, actor: CombatantState, anchor: CombatantState, allies: bool) -> Array[int]:
	return selector.collect(_battle.get_ref(),actor,anchor,allies)

func focused_enemy(actor: CombatantState) -> CombatantState:
	var state: BattleState = _battle.get_ref()
	if not state: return null
	var preferred := unit(actor.action.target_id) if actor.action else null
	if preferred and preferred.hostile != actor.hostile and preferred.health > 0: return preferred
	if not actor.hostile:
		preferred = unit(state.focus_id)
		if preferred and preferred.hostile and preferred.health > 0: return preferred
	return state.first_living(not actor.hostile)

func living(hostile: bool, rear_only := false) -> Array[int]:
	var ids: Array[int] = []
	var state: BattleState = _battle.get_ref()
	if state:
		for member in state.units:
			if member.hostile == hostile and member.health > 0 and (not rear_only or member.rear):
				ids.append(member.id)
	return ids
