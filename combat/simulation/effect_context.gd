class_name EffectContext
extends RefCounted

var _passive: ProfessionDefinition.Passive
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
	if _passive:
		event.passive = true
		event.skill = _passive.title
		event.skill_id = _passive.id
	_events.append(event)
	return event

func for_passive(data: ProfessionDefinition.Passive, on_self := false) -> EffectContext:
	var context := EffectContext.new(_tick, _actor, _actor if on_self else _target, null, _events)
	context._passive = data
	return context

func target_status_value(identity: StringName) -> int:
	return _target.status_value(identity)

func cursed_enemy() -> bool:
	return _actor.hostile != _target.hostile and not _target.in_category(StatusDefinition.Category.CURSE).is_empty()

func gain_energy(amount: int) -> void:
	var before := _actor.energy
	restore_energy(amount)
	if _actor.energy > before:
		_record(BattleEvent.PASSIVE).detail = "+%.1f energy" % (_actor.energy - before)

func advance_other_cooldowns(excluded: StringName, seconds: int) -> void:
	var count := 0
	for slot in _actor.loadout.slots:
		if slot.definition.id == excluded or slot.is_ready(): continue
		slot.advance_cooldown(seconds * BattleState.HZ)
		count += 1
	if count:
		_record(BattleEvent.PASSIVE).detail = "Advanced %d cooldown(s) by %ds" % [count, seconds]

func actor_id() -> int:
	return _actor.id

func target_id() -> int:
	return _target.id

func target_alive() -> bool:
	return _target.health > 0

func has_status(status: StringName) -> bool:
	return _target.has_status(status)

func apply_status(status: StatusDefinition, amount := 0, seconds := -1.0) -> StatusApplicationResult:
	var result := _target.apply_status(status, _actor.id, amount, seconds)
	if result.applied and _skill: result.instance.skill_id = _skill.id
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
	if result.applied and not result.refreshed and status.category == StatusDefinition.Category.STANCE:
		_actor.notify(CombatReaction.Hook.STANCE_STARTED, self, result)
	return result

func heal(amount: int, status: StatusInstance = null) -> void:
	if not target_alive(): return
	var restored := clampi(amount, 0, _target.max_health - _target.health)
	_target.health += restored
	var event := _record(BattleEvent.HEAL)
	event.amount = restored
	if status:
		event.skill = status.definition.title
		event.skill_id = status.definition.id
		event.status_id = status.definition.id
		event.status_title = status.definition.title

func heal_actor(amount: int, status: StatusInstance = null) -> void:
	var context := EffectContext.new(_tick, _actor, _actor, _skill, _events)
	context.heal(amount, status)

func basic_hit() -> void:
	for effect in _actor.definition.basic_attack.effects:
		if effect is DamageEffect:
			effect.resolve(self)
			break

func restore_energy(amount: int) -> void:
	_actor.energy = clampf(_actor.energy + amount, 0, _actor.max_energy)

func attack_value() -> float:
	return _actor.stats.attack_value()

## Convenience operations delegate to the same lifecycle; no special state.
func guard(amount: int) -> void:
	apply_status(preload("res://content/statuses/guard.tres"), amount)

func protect(reduction: int, duration: float) -> void:
	apply_status(preload("res://content/statuses/aegis.tres"), reduction, duration)

func poison(amount: int, seconds: int) -> void:
	apply_status(preload("res://content/statuses/poison.tres"), amount, seconds)

func remove_status(status: StatusInstance) -> void:
	_target.remove_instance(status)

func cleanse(count: int, category := StatusDefinition.Category.AILMENT) -> void:
	var removed := 0
	for i in range(_target.statuses.size()-1, -1, -1):
		if removed == count: break
		if _target.statuses[i].definition.category == category:
			_target.remove_instance(_target.statuses[i])
			removed += 1
	if removed > 0: _record(BattleEvent.CLEANSE).amount = removed

const HitResolver = preload("res://combat/simulation/hit_resolver.gd")

func hit(base: int, bonus: int, removed: StringName) -> HitResult:
	var result := HitResult.new()
	result.base = base
	result.bonus = bonus
	last_hit = result
	_actor.notify(CombatReaction.Hook.HIT_ATTEMPT, self, result)
	if _actor != _target: _target.notify(CombatReaction.Hook.HIT_ATTEMPT, self, result)
	var event := _record(BattleEvent.HIT)
	var chance := _actor.stats.get_value(CombatStat.Type.HIT_CHANCE)
	if result.landed and chance < 1.0 and _actor.hit_rng.randf() >= chance:
		result.landed = false
		result.missed = true
	HitResolver.resolve(self, _target, result)
	event.capture_hit(result)
	if result.landed:
		if not removed.is_empty():
			_target.remove_status(removed)
			event.detail = removed
		_target.health -= result.amount
		damage += result.amount
	_actor.notify(CombatReaction.Hook.HIT_RESOLVED, self, result)
	if _actor != _target: _target.notify(CombatReaction.Hook.HIT_RESOLVED, self, result)
	if _target.health == 0:
		_target.clear_temporary()
		_record(BattleEvent.DEFEAT)
	return result

func periodic_hit(status: StatusInstance) -> void:
	var event := BattleEvent.new(_tick, status.source_id, _target.id, status.definition.title, BattleEvent.PERIODIC_DAMAGE, status.definition.id)
	# The last tick can remove the status before the view consumes this event.
	event.status_icon = status.definition.icon
	event.status_tint = status.definition.tint
	event.source_skill_id = status.skill_id
	event.status_id = status.definition.id
	event.status_title = status.definition.title
	event.amount = 0 if _target.invincible else mini(status.potency, _target.health)
	_target.health -= event.amount
	_events.append(event)
	if _target.health == 0:
		_target.clear_temporary()
		_events.append(BattleEvent.new(_tick, status.source_id, _target.id, status.definition.title, BattleEvent.DEFEAT, status.definition.id))

func interrupt() -> bool:
	if _target.action == null or _target.action.due <= _tick: return false
	_record(BattleEvent.INTERRUPT).detail = _target.action.skill.title
	_target.end_action(false)
	if _actor.hostile != _target.hostile:
		_actor.notify(CombatReaction.Hook.INTERRUPTED_ENEMY, self)
	return true
