class_name BattleSimulation
extends RefCounted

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
			_resolve(unit)
			if not state.outcome.is_empty():
				return
	for unit in state.units:
		if unit.health <= 0 or unit.action != null:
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
	var slot := actor.loadout.get_slot(index)
	var target := _recipient(actor, slot, target_id)
	var reason := ActionRules.rejection(actor, slot, target, true)
	if reason:
		return reason
	if actor.action and actor.action.slot == slot:
		return "Skill already active"
	if slot.definition.pattern == SkillDefinition.Pattern.REAR and not state.is_rear(target):
		return "Choose a rear target"
	actor.pending = CombatantState.Pending.new(slot, target.id)
	_order_event(actor, &"queued", ("All allies" if slot.definition.targets_ally else "All foes") if slot.definition.pattern == SkillDefinition.Pattern.ALL else "")
	return ""


func _recipient(actor: CombatantState, slot: SkillSlotState, id: int) -> CombatantState:
	match slot.definition.pattern:
		SkillDefinition.Pattern.SELF:
			return actor
		SkillDefinition.Pattern.ALL:
			return state.first_living(actor.hostile if slot.definition.targets_ally else not actor.hostile)
	return state.units[id] if id >= 0 and id < state.units.size() else null


func cancel_pending(hero_id: int) -> void:
	if hero_id >= 0 and hero_id < state.party_size and state.units[hero_id].pending:
		_order_event(state.units[hero_id], &"dropped", "Cancelled")
		state.units[hero_id].pending = null


func _order_event(actor: CombatantState, kind: StringName, reason := "") -> void:
	var order := actor.pending
	var event := BattleEvent.new(state.tick, actor.id, order.target_id, order.slot.definition.title, kind)
	event.detail = reason
	events.append(event)


## True means this tick belongs to the command. Rejection releases the AI immediately.
func _handle_pending(actor: CombatantState) -> bool:
	var order := actor.pending
	if actor.delays and order.slot.definition.timing != SkillDefinition.Timing.INSTANT:
		return true
	var target := _recipient(actor, order.slot, order.target_id)
	var reason := ActionRules.rejection(actor, order.slot, target)
	if not reason and start(actor, order.slot, target, true):
		actor.pending = null
		return true
	_order_event(actor, &"dropped", reason if reason else "Skill unavailable")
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
	if skill.pattern == SkillDefinition.Pattern.REAR and not state.is_rear(target):
		return false
	if not actor.pay(skill):
		return false
	actor.action = ActiveAction.new(slot, target.id, state.tick, skill.duration(actor.definition))
	if skill.pattern in [SkillDefinition.Pattern.REAR, SkillDefinition.Pattern.ALL]:
		# Lock recipients at acceptance, in stable formation order.
		actor.action.target_ids.clear()
		for unit in state.units:
			if unit.hostile == target.hostile and unit.health > 0:
				if skill.pattern == SkillDefinition.Pattern.ALL or state.is_rear(unit):
					actor.action.target_ids.append(unit.id)
	var event := BattleEvent.new(state.tick, actor.id, target.id, skill.title, &"start")
	if skill.pattern == SkillDefinition.Pattern.REAR:
		event.detail = "Rear slots targeted"
	event.manual = manual
	event.energy = skill.energy_cost
	event.adrenaline = skill.adrenaline_cost
	events.append(event)
	if actor.action.due == state.tick:
		_resolve(actor)
	return true


func _resolve(actor: CombatantState) -> void:
	var action := actor.action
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
		events.append(BattleEvent.new(state.tick, actor.id, action.target_id, action.skill.title, &"cancel"))
	if damage > 0 and action.skill.timing == SkillDefinition.Timing.WEAPON:
		actor.adrenaline = mini(actor.adrenaline + 1, actor.definition.max_adrenaline)
	actor.end_action(resolved)
	if last_target:
		_check_end(last_target, actor.id)


func _tick_statuses(unit: CombatantState) -> void:
	if unit.protection_ticks > 0:
		unit.protection_ticks -= 1
		if unit.protection_ticks == 0:
			unit.protection = 0
			unit.protection_source = -1
			events.append(BattleEvent.new(state.tick, unit.id, unit.id, "Aegis", &"expire"))
	# Independent timers preserve application order for newest-first cleansing.
	for stack in unit.ailments:
		stack.remaining -= 1
		if stack.remaining % BattleState.HZ != 0:
			continue
		var event := BattleEvent.new(state.tick, stack.source_id, unit.id, "Poison", &"poison_tick")
		event.amount = mini(stack.damage, unit.health)
		unit.health -= event.amount
		events.append(event)
		if unit.health == 0:
			unit.clear_temporary()
			events.append(BattleEvent.new(state.tick, stack.source_id, unit.id, "Poison", &"defeat"))
			_check_end(unit, stack.source_id)
			return
	for i in range(unit.ailments.size()-1, -1, -1):
		if unit.ailments[i].remaining == 0:
			unit.ailments.remove_at(i)


func _check_end(target: CombatantState, source_id: int) -> void:
	if target.health <= 0 and state.focus_id == target.id:
		state.focus_id = -1
	if target.health > 0 or state.first_living(target.hostile) != null:
		return
	state.focus_id = -1
	state.outcome = "Victory" if target.hostile else "Defeat"
	for unit in state.units:
		unit.clear_temporary()
	events.append(BattleEvent.new(state.tick, source_id, target.id, state.outcome, &"end"))
