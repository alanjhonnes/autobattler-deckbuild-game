class_name CombatEventContext
extends RefCounted

## Event participants, attribution and role lookup shared by effect contexts.
var _passive: ProfessionDefinition.Passive
var action: ActiveAction
var battle: BattleContext
var dispatcher: ReactionDispatcher
var trigger_result: Variant
var trigger_status: StatusInstance
var _reaction_owner_id := -1
var _direct := false

class HealthChange:
	var before: int
	var after: int
	var maximum: int
	var source_id: int
	var amount: int
	var kind: StringName
	var status: StatusInstance

	func lethal() -> bool:
		return before > 0 and after == 0

var event_amount := 0
var _tick: int
var _actor: CombatantState
var _target: CombatantState
var _skill: SkillDefinition
var _events: Array[BattleEvent]

func _init(tick: int, actor: CombatantState, target: CombatantState, skill: SkillDefinition, events: Array[BattleEvent], activation: ActiveAction = null, chain: ReactionDispatcher = null) -> void:
	dispatcher = chain if chain else ReactionDispatcher.new()
	action = activation
	battle = actor.battle
	_direct = activation != null
	_tick = tick
	_actor = actor
	_target = target
	_skill = skill
	_events = events

func record(kind: StringName) -> BattleEvent:
	var event := BattleEvent.new(_tick, _actor.id, _target.id, _skill.title if _skill else "", kind, _skill.id if _skill else &"")
	if action:
		event.anchor_id = action.target_id
		event.activation_id = action.activation_id
		event.binding_id = action.binding_id
	event.reaction_owner_id = _reaction_owner_id
	if trigger_status:
		event.application_owner_id = _reaction_owner_id
		event.origin = BattleEvent.Origin.STATUS
		event.emitter_id = trigger_status.definition.id
		event.application_version = trigger_status.version
		event.status_id = trigger_status.definition.id
		event.status_title = trigger_status.definition.title
		event.skill = trigger_status.definition.title
		event.skill_id = trigger_status.definition.id
		event.source_skill_id = trigger_status.skill_id
	if _passive:
		event.passive = true
		event.origin = BattleEvent.Origin.PASSIVE
		event.emitter_id = _passive.id
		event.skill = _passive.title
		event.skill_id = _passive.id
	_events.append(event)
	return event

func target() -> CombatantState:
	return _target

func tags() -> Array[StringName]:
	if action: return action.tags
	if _skill: return _skill.gameplay_tags()
	return []


func actor() -> CombatantState:
	return _actor

func actor_id() -> int:
	return _actor.id

func target_id() -> int:
	return _target.id

func participants_alive() -> bool:
	return _actor.health > 0 and _target.health > 0

func target_alive() -> bool:
	return _target.health > 0

func opposed() -> bool:
	return _actor.hostile != _target.hostile

## A scheduled tick can use the holder as execution context without an event actor.
## For other removals the actor is the unit consuming or cleansing the status.
func event_actor(result: Variant) -> CombatantState:
	if result is HealthChange and result.source_id < 0: return null
	if result is StatusInstance and result.end_reason == StatusInstance.EndReason.EXPIRED and result.source_id < 0: return null
	return _actor

func _role(role: TriggeredReaction.Role, owner: CombatantState, stack: StatusInstance, result: Variant) -> CombatantState:
	match role:
		TriggeredReaction.Role.ACTOR: return event_actor(result)
		TriggeredReaction.Role.TARGET: return _target
		TriggeredReaction.Role.ORIGINAL_TARGET:
			return battle.unit(action.target_id) if battle and action else _target
		TriggeredReaction.Role.STATUS_SOURCE:
			if not stack: return null
			if stack.source_id == owner.id: return owner
			return battle.unit(stack.source_id) if battle else null
	return owner

func _event_amount(result: Variant) -> int:
	if result is HitResult: return result.blocked if result.chance_block else result.amount
	if result is HealthChange: return result.amount
	return 0

func _reaction_origin(stack: StatusInstance, result: Variant) -> StatusInstance:
	if stack: return stack
	if result is StatusApplicationResult: return result.instance
	if result is HealthChange: return result.status
	return result as StatusInstance

func condition_roles(owner: CombatantState, stack: StatusInstance, result: Variant) -> Dictionary:
	var origin := _reaction_origin(stack,result)
	var roles := {}
	for role in TriggeredReaction.Role.values():
		roles[role] = _role(role,owner,origin,result)
	return roles

func stamp_status(stack: StatusInstance, overrides := -1) -> void:
	stack.skill_id = _skill.id if _skill else (_passive.id if _passive else &"")
	if trigger_status:
		stack.skill_id = trigger_status.skill_id
		stack.source_types = trigger_status.source_types.duplicate()
	elif _skill and not _passive:
		stack.source_types = SkillTypeRegistry.resolve(_skill.type_flags)
	if overrides >= 0:
		stack.carried_types = SkillTypeRegistry.selected(overrides)
	else:
		for kind in stack.source_types:
			if kind in SkillTypeRegistry.LASTING: stack.carried_types.append(kind)
	if action:
		stack.activation_id = action.activation_id
		if _direct: stack.binding_id = action.binding_id

func record_periodic(status: StatusInstance, kind: StringName) -> BattleEvent:
	var event := BattleEvent.new(_tick,status.source_id,_target.id,status.definition.title,kind,status.definition.id)
	_events.append(event)
	return event

func direct_action() -> ActiveAction:
	return action if _direct else null
