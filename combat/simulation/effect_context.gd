class_name EffectContext
extends RefCounted

var damage := 0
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
	var event := BattleEvent.new(_tick, _actor.id, _target.id, _skill.title, kind)
	_events.append(event)
	return event


func has_status(status: StringName) -> bool:
	return _target.has_status(status)


func apply_status(status: StringName) -> void:
	_target.statuses[status] = true
	_record(&"status").detail = status


func heal(amount: int) -> void:
	if _target.health <= 0:
		return
	var restored := clampi(amount, 0, _target.definition.max_health - _target.health)
	_target.health += restored
	_record(&"heal").amount = restored


func attack_value() -> int:
	return _actor.definition.attack


func guard(amount: int) -> void:
	_target.guard = amount
	_record(&"status").detail = "Guard"


func protect(reduction: int, duration: float) -> void:
	_target.protection_source = _actor.id
	_target.protection = reduction
	_target.protection_ticks = BattleState.ticks(duration)
	_record(&"protect").amount = reduction


func poison(amount: int, seconds: int) -> void:
	_target.ailments.append(AilmentStack.new(_actor.id, amount, seconds))
	_record(&"poison").amount = _target.ailments.size()


func cleanse(count: int) -> void:
	var removed := mini(count, _target.ailments.size())
	for i in removed:
		_target.ailments.pop_back()
	if removed > 0:
		_record(&"cleanse").amount = removed


func hit(base: int, bonus: int, removed: StringName) -> void:
	var event := _record(&"hit")
	var blocked := mini(_target.protection, base + bonus)
	event.protection_source = _target.protection_source
	if _target.guard > 0 and base + bonus > blocked:
		event.guard_blocked = mini(_target.guard, base + bonus - blocked)
		blocked += event.guard_blocked
		_target.guard = 0
		event.guard_used = true
	event.amount = clampi(base + bonus - blocked, 0, _target.health)
	event.blocked = blocked
	event.bonus = bonus
	if not removed.is_empty():
		_target.statuses.erase(removed)
		event.detail = removed
	_target.health -= event.amount
	damage += event.amount
	if _target.health == 0:
		_target.clear_temporary()
		_record(&"defeat")


func interrupt() -> bool:
	if _target.action == null or _target.action.due <= _tick:
		return false
	_record(&"interrupt").detail = _target.action.skill.title
	_target.end_action(false)
	return true
