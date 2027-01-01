@tool
class_name AdvanceCooldownsEffect
extends SkillEffect

@export var seconds := 1.0
## Percentage of remaining work, added to the flat adjustment.
@export_range(0,100) var percent := 0.0
@export var required_tags: Array[StringName] = []
@export var excluded_tags: Array[StringName] = []
@export var include_origin := false
@export var longest_only := false
@export var increase := false

func display_amount() -> int:
	return roundi(seconds)

func matching(unit: CombatantState, origin: StringName) -> Array[SkillSlotState]:
	var slots: Array[SkillSlotState] = []
	for slot in unit.loadout.slots:
		if not slot.remaining or (origin and not include_origin and slot.binding_id == origin): continue
		if not GameplayTag.matches(slot.tags(),required_tags,excluded_tags): continue
		if longest_only and slots:
			if slot.work_remaining > slots[0].work_remaining: slots[0] = slot
		else: slots.append(slot)
	return slots

func resolve(context: EffectContext) -> void:
	var origin: StringName
	if context.trigger_result is StatusInstance: origin = context.trigger_result.binding_id
	elif context.action and context.actor() == context.target(): origin = context.action.binding_id
	var slots := matching(context.target(),origin)
	for slot in slots:
		var adjustment := seconds * BattleState.HZ + slot.work_remaining * percent / 100.0
		if increase:
			# Never extend a timer beyond its original duration or invalidate a save.
			var ceiling := slot.cooldown_ticks
			if not ceiling: ceiling = BattleState.ticks(slot.definition.cooldown_parameter.for_caster(context.target()))
			if ceiling > slot.work_remaining:
				slot.work_remaining = minf(ceiling,slot.work_remaining + adjustment)
				slot.cooldown_ticks = ceiling
		else: slot.advance_cooldown(adjustment)
	if slots:
		context.record(BattleEvent.PASSIVE).detail = "%s %d cooldown(s) by %s" % ["Extended" if increase else "Advanced",slots.size(),_amount()]

func _amount() -> String:
	var parts := PackedStringArray()
	if seconds: parts.append("%ss" % seconds)
	if percent: parts.append("%s%%" % percent)
	return " + ".join(parts)

func describe() -> String:
	return "%s %s%s cooldowns by %s" % ["Increase" if increase else "Reduce","longest " if longest_only else "", " ".join(required_tags).capitalize() if required_tags else "skill",_amount()]

func validate() -> PackedStringArray:
	if not GameplayTag.valid(required_tags,excluded_tags) or not is_finite(seconds) or seconds < 0 or not is_finite(percent) or percent < 0 or percent > 100 or seconds + percent <= 0:
		return PackedStringArray(["Invalid cooldown adjustment"])
	return PackedStringArray()
