class_name BattleSimulation
extends RefCounted

signal skill_resolved(actor_id: int, skill_id: StringName)

var state: BattleState
var events: Array[BattleEvent] = []
var _policy: PriorityAI
var _fraction := 0.0


func _init(encounter: EncounterDefinition, policy: PriorityAI) -> void:
	state = BattleState.new(encounter)
	_policy = policy


## Return unused simulation seconds when a battle ends mid-frame.
func advance(seconds: float) -> float:
	if not is_finite(seconds) or seconds <= 0:
		return 0.0
	_fraction += seconds * BattleState.HZ
	while _fraction >= 1.0 - 0.0000001 and state.outcome.is_empty():
		_fraction -= 1.0
		step()
	if state.outcome:
		var unused := maxf(0.0, _fraction / BattleState.HZ)
		_fraction = 0.0
		return unused
	return 0.0


func step() -> void:
	if not state.outcome.is_empty():
		return
	state.tick += 1
	for unit in state.units:
		if unit.health > 0:
			unit.advance()
			_tick_statuses(unit)
			if not state.outcome.is_empty():
				return
	# Complete due actions before choosing new ones. The roster fixes tie order.
	for unit in state.units:
		if unit.action != null and unit.action.due <= state.tick:
			_resolve(unit, unit.action)
			if not state.outcome.is_empty():
				return
	for unit in state.units:
		if unit.health <= 0:
			continue
		if unit.pending and _handle_pending(unit):
			if state.outcome:
				return
			continue
		var choice := _policy.choose(unit, state)
		if choice != null:
			start(unit, choice.slot, choice.target)
			if not state.outcome.is_empty():
				return


func queue_skill(hero_id: int, index: int, target_id: int) -> String:
	if state.outcome or hero_id < 0 or hero_id >= state.party_size:
		return "Hero unavailable"
	var actor := state.units[hero_id]
	if index < 0 or index >= actor.definition.priorities.size():
		return "Choose an equipped skill"
	return queue_order(hero_id,index,target_id)


## The sandbox can drive either side, including its basic attack.
func queue_order(unit_id: int, index: int, target_id: int) -> String:
	if state.outcome or unit_id < 0 or unit_id >= state.units.size():
		return "Unit unavailable"
	var actor := state.units[unit_id]
	if index < 0 or index >= actor.loadout.slots.size():
		return "Skill unavailable"
	var slot := actor.loadout.get_slot(index)
	var target := _recipient(actor, slot, target_id)
	var reason := ActionRules.rejection(actor, slot, target, true)
	if reason:
		return reason
	if actor.action and actor.action.slot == slot:
		return "Skill already active"
	actor.pending = CombatantState.Pending.new(slot, target.id)
	_order_event(actor, BattleEvent.QUEUED, slot.definition.targeting.order_detail(slot.definition.targets_ally))
	return ""


func _recipient(actor: CombatantState, slot: SkillSlotState, id: int) -> CombatantState:
	return slot.definition.targeting.anchor(actor, state, id, slot.definition.targets_ally)


func cancel_pending(hero_id: int) -> void:
	if hero_id >= 0 and hero_id < state.party_size and state.units[hero_id].pending:
		_order_event(state.units[hero_id], BattleEvent.DROPPED, "Cancelled")
		state.units[hero_id].pending = null


func _order_event(actor: CombatantState, kind: StringName, reason := "") -> void:
	var order := actor.pending
	var event := BattleEvent.new(state.tick, actor.id, order.target_id, order.slot.definition.title, kind, order.slot.definition.id)
	event.detail = reason
	events.append(event)


## True means this tick belongs to the command. Rejection releases the AI immediately.
func _handle_pending(actor: CombatantState) -> bool:
	var order := actor.pending
	if (actor.action or actor.delays) and order.slot.definition.timing != SkillDefinition.Timing.INSTANT:
		return true
	var target := _recipient(actor, order.slot, order.target_id)
	var reason := ActionRules.rejection(actor, order.slot, target)
	if not reason and start(actor, order.slot, target, true):
		actor.pending = null
		return true
	_order_event(actor, BattleEvent.DROPPED, reason if reason else "Skill unavailable")
	actor.pending = null
	return false


func set_focus(id: int) -> bool:
	if state.outcome or id < -1 or id >= state.units.size():
		return false
	if id >= 0 and (not state.units[id].hostile or state.units[id].health <= 0):
		return false
	state.focus_id = id
	return true


func start(actor: CombatantState, slot: SkillSlotState, target: CombatantState, manual := false) -> bool:
	if not state.outcome.is_empty() or not ActionRules.allowed(actor, slot, target):
		return false
	if not actor.loadout.slots.has(slot) or not state.units.has(actor) or not state.units.has(target):
		return false
	var skill := slot.definition
	if not actor.pay(skill):
		return false
	var action := ActiveAction.new(slot, target.id, state.tick, actor.activation_time(skill))
	action.target_ids = skill.targeting.collect(state, actor, target, skill.targets_ally)
	if skill.timing != SkillDefinition.Timing.INSTANT:
		actor.action = action
	var event := BattleEvent.new(state.tick, actor.id, target.id, skill.title, BattleEvent.START, skill.id)
	event.detail = skill.targeting.start_detail()
	event.manual = manual
	event.energy = skill.energy_cost
	event.adrenaline = skill.adrenaline_cost
	events.append(event)
	if skill.timing == SkillDefinition.Timing.INSTANT:
		_resolve(actor, action)
	return true


func _resolve(actor: CombatantState, action: ActiveAction) -> void:
	var resolved := false
	var damage := 0
	var last_target: CombatantState
	for id in action.target_ids:
		var target := state.units[id]
		if target.health <= 0:
			continue
		resolved = true
		var context := EffectContext.new(state.tick, actor, target, action.skill, events)
		for effect in action.skill.effects:
			if target.health <= 0:
				break
			effect.resolve(context)
		damage += context.damage
		last_target = target
		if target.health <= 0 and target.id == state.focus_id:
			state.focus_id = -1
	if not resolved:
		events.append(BattleEvent.new(state.tick, actor.id, action.target_id, action.skill.title, BattleEvent.CANCEL, action.skill.id))
	if damage > 0 and action.skill.timing == SkillDefinition.Timing.WEAPON:
		actor.adrenaline = mini(actor.adrenaline + 1, actor.max_adrenaline)
	if resolved and last_target:
		var resolved_context := EffectContext.new(state.tick, actor, last_target, action.skill, events)
		actor.notify(CombatReaction.Hook.ACTION_RESOLVED, resolved_context, action)
	actor.end_action(resolved, action)
	if resolved:
		skill_resolved.emit(actor.id,action.skill.id)
	if last_target:
		_check_end(last_target, actor.id)


func _tick_statuses(unit: CombatantState) -> void:
	for status in unit.ordered_statuses():
		if status not in unit.statuses: continue
		status.elapsed += 1
		if status.timed: status.remaining -= 1
		# A prior enemy or benched caster has no slot in this encounter.
		var source := state.units[status.source_id] if status.source_id >= 0 else unit
		var context := EffectContext.new(state.tick, source, unit, null, events)
		for behavior in status.definition.behaviors:
			behavior.tick(context, status)
			if unit.health <= 0:
				_check_end(unit, status.source_id)
				return
		if status.timed and status.remaining == 0 and status in unit.statuses:
			unit.remove_instance(status)
			if status.definition.category == StatusDefinition.Category.STANCE:
				unit.notify(CombatReaction.Hook.STANCE_EXPIRED, context, status)
			if status.definition.report_expiry:
				events.append(BattleEvent.new(state.tick, unit.id, unit.id, status.definition.title, BattleEvent.EXPIRE, status.definition.id))


func _check_end(target: CombatantState, source_id: int) -> void:
	if target.health <= 0 and state.focus_id == target.id:
		state.focus_id = -1
	if target.health > 0 or state.first_living(target.hostile) != null:
		return
	state.focus_id = -1
	state.outcome = "Victory" if target.hostile else "Defeat"
	for unit in state.units:
		unit.clear_actions()
	events.append(BattleEvent.new(state.tick, source_id, target.id, state.outcome, BattleEvent.END))
