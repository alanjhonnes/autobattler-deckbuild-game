class_name BattleSimulation
extends RefCounted

signal skill_resolved(actor_id: int, skill_id: StringName)

var state: BattleState
var events: Array[BattleEvent] = []
var _next_activation_id := 1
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
	for unit in state.units: unit.advance_triggers()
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
		if unit.health <= 0 or unit.is_stunned():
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
	if slot.definition.targeting.pattern == TargetSelector.Pattern.ALL:
		# The command bar and queued orders must agree on a qualifying anchor.
		var eligible := ActionRules.command(actor,slot)
		if eligible.allowed(): return eligible.anchor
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
	if state.outcome or actor not in state.units or target not in state.units or slot not in actor.loadout.slots:
		return false
	var eligible := ActionRules.check(actor,slot,target)
	if not actor.commit(eligible): return false
	var skill := slot.definition
	var action := ActiveAction.new(slot, target.id, state.tick, eligible.duration)
	action.activation_id = _next_activation_id
	_next_activation_id += 1
	action.target_ids = eligible.recipients
	action.tags = eligible.tags
	action.modifiers = eligible.modifiers
	action.energy_paid = eligible.energy
	action.adrenaline_paid = eligible.adrenaline
	slot.resolving = true
	if skill.timing != SkillDefinition.Timing.INSTANT:
		actor.action = action
	var event := BattleEvent.new(state.tick, actor.id, target.id, skill.title, BattleEvent.START, skill.id)
	event.detail = skill.targeting.start_detail()
	event.manual = manual
	event.energy = action.energy_paid
	event.adrenaline = action.adrenaline_paid
	event.activation_id = action.activation_id
	event.binding_id = action.binding_id
	events.append(event)
	if not action.modifiers.matches.is_empty():
		var context := EffectContext.new(state.tick,actor,actor,skill,events,action)
		var first_event := events.size()
		EmpowermentRuntime.consume(actor,action,context)
		_finish_defeats(first_event)
	slot.resolving = false
	if state.outcome or actor.health <= 0:
		action.result.phase = ActionResult.Phase.CANCELLED
		return true
	if skill.timing == SkillDefinition.Timing.INSTANT:
		_resolve(actor, action)
	return true


func _resolve(actor: CombatantState, action: ActiveAction) -> void:
	var first_event := events.size()
	var resolved := false
	action.slot.resolving = true
	for id in action.target_ids:
		if actor.health <= 0: break
		var target := state.units[id]
		if target.health <= 0:
			continue
		resolved = true
		action.result.recipient(id)
		var context := EffectContext.new(state.tick, actor, target, action.skill, events,action)
		for effect in action.skill.effects:
			if actor.health <= 0: break
			# A killing hit can still be followed by a branch for living recipients.
			if target.health <= 0 and not effect is TargetedEffect: continue
			if effect.can_target(target): effect.resolve(context)
		if target.health <= 0 and target.id == state.focus_id:
			state.focus_id = -1
	resolved = resolved and actor.health > 0 and action.result.phase == ActionResult.Phase.ACTIVE
	action.result.phase = ActionResult.Phase.COMPLETED if resolved else ActionResult.Phase.CANCELLED
	if not resolved:
		var cancelled := BattleEvent.new(state.tick, actor.id, action.target_id, action.skill.title, BattleEvent.CANCEL, action.skill.id)
		cancelled.activation_id = action.activation_id
		cancelled.binding_id = action.binding_id
		events.append(cancelled)
	if resolved and action.result.damage > 0 and GameplayTag.ATTACK in action.tags:
		actor.adrenaline = mini(actor.adrenaline + 1, actor.max_adrenaline)
	if resolved and actor.health > 0:
		var resolved_context := EffectContext.new(state.tick, actor, state.units[action.target_id], action.skill, events,action)
		resolved_context.damage = action.result.damage
		var refund := action.modifiers.energy_refund(action.energy_paid)
		if refund > 0:
			resolved_context.linked(action,true).gain_energy(refund)
		actor.notify(CombatReaction.Hook.ACTION_RESOLVED, resolved_context, action)
	actor.end_action(resolved, action)
	action.slot.resolving = false
	if resolved:
		skill_resolved.emit(actor.id,action.skill.id)
	_finish_defeats(first_event)


## A counterattack or secondary target can end the fight before the last recipient.
func _finish_defeats(first_event: int) -> void:
	for i in range(first_event,events.size()):
		var event := events[i]
		if event.kind == BattleEvent.DEFEAT:
			_check_end(state.units[event.target_id],event.actor_id)
			if state.outcome: return


func _tick_statuses(unit: CombatantState) -> void:
	if unit.statuses.is_empty(): return
	var ordered := unit.ordered_statuses()
	var groups := {}
	# Advance the snapshot before reactions so every contributing stack has
	# spent this tick, including stacks that will expire immediately afterward.
	for status in ordered:
		status.elapsed += 1
		if status.timed: status.remaining -= 1
		var data := status.definition
		if data.category != StatusDefinition.Category.AILMENT or data.stacking != StatusDefinition.Stacking.INDEPENDENT: continue
		for behavior in data.behaviors:
			if behavior is PeriodicDamageBehavior and behavior.due(status):
				if not groups.has(data.id): groups[data.id] = []
				groups[data.id].append(status)
				break
	for status in ordered:
		if not unit.status_index.contains(status): continue
		# Most periodic stacks have no work between scheduled ticks.
		if not (status.timed and status.remaining <= 0):
			var behaviors := status.definition.behaviors
			if behaviors.is_empty(): continue
			if behaviors.size() == 1 and behaviors[0].get_script() == preload("res://combat/effects/periodic_damage_behavior.gd"):
				if not (behaviors[0] as PeriodicDamageBehavior).due(status): continue
		# A prior enemy or benched caster has no slot in this encounter.
		var source := state.units[status.source_id] if status.source_id >= 0 else unit
		var first_event := events.size()
		var version := status.version
		var context := EffectContext.new(state.tick, source, unit, null, events)
		for behavior in status.definition.behaviors:
			if not unit.status_index.contains(status) or status.version != version: break
			if behavior is PeriodicDamageBehavior and groups.has(status.definition.id):
				var group: Array = groups[status.definition.id]
				if group.is_empty() or not behavior.due(status): continue
				behavior.tick_group(context,group)
				group.clear()
			else:
				behavior.tick(context, status)
			if unit.health <= 0:
				_check_end(unit, status.source_id)
				return
		if status.version == version and status.timed and status.remaining <= 0 and unit.status_index.contains(status):
			unit.remove_instance(status,StatusInstance.EndReason.EXPIRED)
			context.status_ended(unit,status)
			if status.definition.category == StatusDefinition.Category.STANCE:
				unit.notify(CombatReaction.Hook.STANCE_ENDED, context, status)
				unit.notify(CombatReaction.Hook.STANCE_EXPIRED, context, status)
			if status is EmpowermentState:
				var expired := BattleEvent.new(state.tick,unit.id,unit.id,status.definition.title,BattleEvent.GRANT_EXPIRED,status.definition.id)
				expired.origin = BattleEvent.Origin.EMPOWERMENT
				expired.emitter_id = status.definition.id
				expired.application_version = status.version
				expired.status_id = status.definition.id
				expired.origin_id = status.source_id
				expired.source_skill_id = status.skill_id
				expired.binding_id = status.binding_id
				expired.status_title = status.definition.title
				events.append(expired)
			elif status.definition.report_expiry:
				var ended := BattleEvent.new(state.tick, unit.id, unit.id, status.definition.title, BattleEvent.EXPIRE, status.definition.id)
				ended.origin = BattleEvent.Origin.STATUS
				ended.emitter_id = status.definition.id
				ended.status_id = status.definition.id
				ended.application_version = status.version
				events.append(ended)
		_finish_defeats(first_event)
		if state.outcome: return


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
