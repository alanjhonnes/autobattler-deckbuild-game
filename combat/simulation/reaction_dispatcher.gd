class_name ReactionDispatcher
extends RefCounted

## One synchronous chain, shared by every child context. Scheduled ticks start fresh.
const MAX_DEPTH := 32
# Bound recursive work without truncating the listeners of an admitted event.
const MAX_NESTED_EXECUTIONS := 4096
var _depth := 0
var _nested_executions := 0
var _active: Array = []
var _warned := false

class Listener:
	var owner: CombatantState
	var status: StatusInstance
	var version := 0
	var callback: RefCounted

	func _init(unit: CombatantState, effect: RefCounted, stack: StatusInstance = null) -> void:
		owner = unit
		status = stack
		if stack: version = stack.version
		callback = effect

	func current(departing: bool) -> bool:
		if departing: return owner.health > 0
		if status: return owner.status_index.contains(status) and version == status.version
		if callback is ReactionState: return callback in owner.passive_states
		return callback in owner.reactions

func _capture(unit: CombatantState, hook: CombatReaction.Hook, listeners: Array[Listener]) -> void:
	var candidates := unit.status_index.listeners(hook)
	if CombatantState.Stats.profile: CombatantState.Stats.candidates += candidates.size()
	for status in candidates:
		for behavior in status.definition.behaviors:
			if behavior.listens_to(hook): listeners.append(Listener.new(unit,behavior,status))
		for state in status.triggers:
			if state.rule.trigger == hook: listeners.append(Listener.new(unit,state,status))
	for state in unit.passive_states:
		if state.rule.trigger == hook: listeners.append(Listener.new(unit,state))
	for reaction in unit.reactions:
		listeners.append(Listener.new(unit,reaction))

func dispatch(hook: CombatReaction.Hook, context: EffectContext, result: Variant, first: CombatantState, second: CombatantState = null) -> void:
	if _depth == 0:
		_nested_executions = 0
		_warned = false
	elif _depth >= MAX_DEPTH or _nested_executions >= MAX_NESTED_EXECUTIONS:
		# Block only new descendants. Already captured siblings and passives
		# must still get their turn, even when an earlier branch ran away.
		if not _warned:
			_warned = true
			push_warning("Combat reaction budget exhausted")
		return
	var listeners: Array[Listener] = []
	# Only the removed stance sees its own exit. Live passives still receive
	# STANCE_EXPIRED separately on natural expiry.
	var ending := hook in [CombatReaction.Hook.STANCE_ENDED, CombatReaction.Hook.STATUS_ENDED]
	if ending:
		var removed := result as StatusInstance
		for state in removed.triggers:
			if state.rule.trigger == hook: listeners.append(Listener.new(first,state,removed))
	if hook != CombatReaction.Hook.STANCE_ENDED:
		_capture(first,hook,listeners)
		if second and second != first: _capture(second,hook,listeners)
	if listeners.is_empty(): return
	_depth += 1
	for listener in listeners:
		if hook == CombatReaction.Hook.HIT_ATTEMPT and not context.participants_alive(): break
		if ending and first.health <= 0: break
		var departing: bool = ending and listener.status == result
		if not listener.current(departing): continue
		var cb := listener.callback
		var stack := listener.status
		var owner := listener.owner
		# A refresh replaces ReactionState but must not re-enter an active rule.
		var token := [owner.id,stack,cb.rule.key if cb is ReactionState else cb]
		if token in _active: continue
		if cb is ReactionState:
			if not cb.ready() or not cb.rule.accepts(context,owner,stack,result): continue
			if cb.rule.once_per_action:
				if not context.action or context.action.fired_rules.has(token): continue
				if cb.rule.every > 1: context.action.fired_rules[token] = true
			if not cb.qualifies(context): continue
		if _depth > 1: _nested_executions += 1
		_active.append(token)
		if cb is ReactionState:
			var committed := false
			for effect in cb.rule.effects:
				if not listener.current(departing): break
				var child := context.payload(cb.rule,owner,stack,result)
				if not child: break
				if not committed:
					if cb.rule.once_per_action: context.action.fired_rules[token] = true
					cb.commit()
					committed = true
				if effect.can_target(child.target()): effect.resolve(child)
			# A lethal third strike still completes its cycle with no living recipient.
			if not committed and (cb.rule.every > 1 or cb.rule.scope != TriggeredReaction.Scope.GLOBAL):
				cb.commit()
		elif cb is StatusBehavior:
			cb.react(hook,context.reaction_child(result),stack,owner.id,result)
		else:
			cb.react(hook,context.reaction_child(result),result)
		_active.pop_back()
	_depth -= 1
