class_name EffectContext
extends RefCounted

var damage := 0
var last_hit: HitResult
var _tick: int
var _actor: CombatantState
var _target: CombatantState
var _skill: SkillDefinition
var _events: Array[BattleEvent]

func _init(tick: int, actor: CombatantState, target: CombatantState, skill: SkillDefinition, events: Array[BattleEvent]) -> void:
	_tick = tick
	_actor = actor
	_target = target
	_skill = skill
	_events = events

func _record(kind: StringName) -> BattleEvent:
	var event := BattleEvent.new(_tick, _actor.id, _target.id, _skill.title if _skill else "", kind, _skill.id if _skill else &"")
	_events.append(event)
	return event

func target_alive() -> bool:
	return _target.health > 0

func has_status(status: StringName) -> bool:
	return _target.has_status(status)

func apply_status(status: StatusDefinition, amount := 0, seconds := -1.0) -> StatusApplicationResult:
	var result := _target.apply_status(status, _actor.id, amount, seconds)
	var event := _record(status.apply_event)
	event.status_id = status.id
	event.status_title = status.title
	event.applied = result.applied
	event.refreshed = result.refreshed
	if status.apply_event == BattleEvent.STATUS: event.detail = status.title
	match status.amount_mode:
		StatusDefinition.Amount.POTENCY: event.amount = amount
		StatusDefinition.Amount.STACK_COUNT:
			for instance in _target.statuses:
				if instance.definition.id == status.id: event.amount += 1
	if result.applied and status.category == StatusDefinition.Category.BUFF:
		_actor.notify(CombatReaction.Hook.BUFF_APPLIED, self, result)
	return result

func heal(amount: int) -> void:
	if not target_alive(): return
	var restored := clampi(amount, 0, _target.definition.max_health - _target.health)
	_target.health += restored
	_record(BattleEvent.HEAL).amount = restored

func heal_actor(amount: int) -> void:
	var context := EffectContext.new(_tick, _actor, _actor, _skill, _events)
	context.heal(amount)

func restore_energy(amount: int) -> void:
	_actor.energy = clampf(_actor.energy + amount, 0, _actor.definition.max_energy)

func attack_value() -> int:
	return roundi(_actor.stat(CombatStat.Type.ATTACK, _actor.definition.attack))

## Convenience operations delegate to the same lifecycle; no special state.
func guard(amount: int) -> void:
	apply_status(preload("res://content/statuses/guard.tres"), amount)

func protect(reduction: int, duration: float) -> void:
	apply_status(preload("res://content/statuses/aegis.tres"), reduction, duration)

func poison(amount: int, seconds: int) -> void:
	apply_status(preload("res://content/statuses/poison.tres"), amount, seconds)

func remove_status(status: StatusInstance) -> void:
	_target.statuses.erase(status)

func cleanse(count: int, category := StatusDefinition.Category.AILMENT) -> void:
	var removed := 0
	for i in range(_target.statuses.size()-1, -1, -1):
		if removed == count: break
		if _target.statuses[i].definition.category == category:
			_target.statuses.remove_at(i)
			removed += 1
	if removed > 0: _record(BattleEvent.CLEANSE).amount = removed

func hit(base: int, bonus: int, removed: StringName) -> HitResult:
	var result := HitResult.new()
	last_hit = result
	_actor.notify(CombatReaction.Hook.HIT_ATTEMPT, self, result)
	if _actor != _target: _target.notify(CombatReaction.Hook.HIT_ATTEMPT, self, result)
	var event := _record(BattleEvent.HIT)
	event.landed = result.landed
	if result.landed:
		var ordered := _target.statuses.duplicate()
		ordered.sort_custom(func(a: StatusInstance, b: StatusInstance): return a.definition.priority < b.definition.priority if a.definition.priority != b.definition.priority else a.order < b.order)
		for status in ordered:
			for behavior in status.definition.behaviors:
				result.blocked += behavior.mitigate(self, status, event, maxi(0, base + bonus - result.blocked))
		event.amount = clampi(base + bonus - result.blocked, 0, _target.health)
		event.blocked = result.blocked
		event.bonus = bonus
		if not removed.is_empty():
			_target.remove_status(removed)
			event.detail = removed
		_target.health -= event.amount
		damage += event.amount
	result.amount = event.amount
	result.mitigations.assign(event.mitigations)
	_actor.notify(CombatReaction.Hook.HIT_RESOLVED, self, result)
	if _actor != _target: _target.notify(CombatReaction.Hook.HIT_RESOLVED, self, result)
	if _target.health == 0:
		_target.clear_temporary()
		_record(BattleEvent.DEFEAT)
	return result

func periodic_hit(status: StatusInstance) -> void:
	var event := BattleEvent.new(_tick, status.source_id, _target.id, status.definition.title, BattleEvent.PERIODIC_DAMAGE, status.definition.id)
	event.status_id = status.definition.id
	event.status_title = status.definition.title
	event.amount = mini(status.potency, _target.health)
	_target.health -= event.amount
	_events.append(event)
	if _target.health == 0:
		_target.clear_temporary()
		_events.append(BattleEvent.new(_tick, status.source_id, _target.id, status.definition.title, BattleEvent.DEFEAT, status.definition.id))

func interrupt() -> bool:
	if _target.action == null or _target.action.due <= _tick: return false
	_record(BattleEvent.INTERRUPT).detail = _target.action.skill.title
	_target.end_action(false)
	return true
