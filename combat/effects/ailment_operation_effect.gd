class_name AilmentOperationEffect
extends SkillEffect

enum Operation { EXTEND, REFRESH, DETONATE, CONVERT, DUPLICATE }
@export var operation := Operation.EXTEND
@export var ailment: StatusDefinition
@export var oldest_first := false
@export var count := 0
@export var seconds := 1.0
@export var destination: ApplyStatusEffect
@export var stack_cap := 0

func resolve(ctx: EffectContext) -> void:
	var selected: Array[StatusInstance] = []
	for stack in ctx.target().statuses:
		if stack.definition.id == ailment.id: selected.append(stack)
	if not oldest_first: selected.reverse()
	if count > 0 and selected.size() > count: selected.resize(count)
	var total := 0
	for stack in selected:
		if not ctx.target_alive() or ctx.actor().health <= 0: break
		if stack not in ctx.target().statuses: continue
		match operation:
			Operation.EXTEND:
				ctx.retime(stack,stack.remaining + BattleState.ticks(seconds))
			Operation.REFRESH:
				ctx.retime(stack,stack.duration_ticks)
			Operation.DETONATE:
				var damage := 0
				var periodic := false
				for behavior in stack.definition.behaviors:
					if behavior is PeriodicDamageBehavior:
						periodic = true
						damage += behavior.pending_damage(stack)
				if periodic:
					total += damage
					ctx.spend_stack(stack)
			Operation.CONVERT:
				if not destination.status.validate().is_empty(): continue
				# Replacing the source frees one slot. Preserve it if the destination is full.
				if not ctx.target().can_add_stack(destination.status,stack): break
				if ctx.target().battle and not ctx.target().battle.stack_available(): break
				ctx.spend_stack(stack)
				if ctx.target_alive(): destination.resolve(ctx)
			Operation.DUPLICATE:
				if stack.timed and stack.remaining <= 0: continue
				if not ctx.target().can_add_stack(ailment): break
				if stack_cap and ctx.target().statuses.filter(func(s): return s.definition.id == ailment.id).size() >= stack_cap: break
				ctx.apply_status(ailment,stack.potency,-1,stack)
	if total > 0 and ctx.target_alive(): ctx.indirect_damage(total)

func children() -> Array[SkillEffect]:
	if destination: return [destination]
	return []

func referenced_statuses() -> Array[StatusDefinition]:
	if ailment: return [ailment]
	return []

func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if operation not in Operation.values() or count < 0 or stack_cap < 0: errors.append("Invalid operation or stack limit")
	if not _valid_ailment(ailment): errors.append("Expected an independent timed ailment")
	if operation == Operation.EXTEND and (not is_finite(seconds) or seconds <= 0): errors.append("Invalid extension")
	if operation == Operation.CONVERT:
		if not destination or not _valid_ailment(destination.status) or destination.status == ailment or destination.stack_count != 1 or destination.lifetime() == 0:
			errors.append("Conversion requires one timed destination stack")
	elif destination: errors.append("Only conversion accepts a destination")
	return errors

func _valid_ailment(data: StatusDefinition) -> bool:
	return data and data.category == StatusDefinition.Category.AILMENT and data.stacking == StatusDefinition.Stacking.INDEPENDENT and data.duration > 0

func describe() -> String:
	var text := "%s %s %s" % [Operation.keys()[operation].capitalize(),str(count) if count else "all",ailment.title]
	if operation == Operation.EXTEND: text += " by %ss" % seconds
	if destination: text += " → " + destination.describe()
	if stack_cap: text += " (cap %d)" % stack_cap
	return text
