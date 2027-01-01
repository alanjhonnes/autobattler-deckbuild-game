@tool
class_name ConditionalEffect
extends SkillEffect

## A gate on a branch of the effect graph, never on the whole skill's eligibility.
enum Check { PRIOR_STACKS, PRIOR_ABSENT, EMPOWERED, CONDITION }
@export var condition: CombatCondition
@export var check := Check.PRIOR_STACKS
@export var status: StatusDefinition
@export var minimum := 1
@export var consume := 0
@export var effects: Array[SkillEffect] = []

func resolve(context: EffectContext) -> void:
	if check == Check.CONDITION:
		if not condition.matches(context.actor(),context.target(),context): return
	elif check == Check.EMPOWERED:
		if not context.empowered(): return
	else:
		var hit := context.trigger_result as HitResult
		if not hit or not hit.landed: return
		var prior: int = hit.prior_counts.get(status.id,0)
		if check == Check.PRIOR_ABSENT:
			if prior > 0: return
		elif prior < minimum:
			return
		if consume > 0 and not context.consume_stacks(status,consume): return
	for effect in effects:
		if not context.participants_alive(): break
		if effect.can_target(context.target()): effect.resolve(context)

func children() -> Array[SkillEffect]:
	return effects

func referenced_statuses() -> Array[StatusDefinition]:
	if condition: return condition.statuses()
	if status: return [status]
	return []

func links() -> Array[Relationship]:
	if check != Check.PRIOR_STACKS or not status: return []
	return [Relationship.new(Relation.CONSUMES if consume else Relation.EXPLOITS,status)]

func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if check not in Check.values() or effects.is_empty(): errors.append("Invalid conditional branch")
	if check == Check.CONDITION:
		if not condition or not condition.valid(true,true): errors.append("Invalid effect condition")
	elif check != Check.EMPOWERED and not status: errors.append("Missing prior status")
	if check == Check.EMPOWERED and status: errors.append("Empowered checks do not use a status")
	if minimum < 1 or consume < 0 or consume > minimum or (consume and check != Check.PRIOR_STACKS):
		errors.append("Invalid stack threshold or cost")
	if consume and status and status.category != StatusDefinition.Category.AILMENT:
		errors.append("Only ailment stacks can be spent")
	return errors

func scaling_description() -> PackedStringArray:
	var parts := PackedStringArray()
	for effect in effects: parts.append_array(effect.scaling_description())
	return parts

func describe() -> String:
	return preview_text(0,null)

func describe_for(attack: float) -> String:
	return preview_text(attack,null)

func preview_text(attack: float, modifiers: ActionExecutionModifiers) -> String:
	var label := "If empowered"
	if check == Check.CONDITION: label = "If " + condition.describe()
	if check == Check.PRIOR_STACKS:
		label = "If target already had %d+ %s" % [minimum,status.title]
		if consume: label += ", consume %d" % consume
	elif check == Check.PRIOR_ABSENT:
		label = "If target had no " + status.title
	var parts := PackedStringArray([label])
	for effect in effects:
		if modifiers: parts.append(effect.preview_text(attack,modifiers))
		elif attack > 0: parts.append(effect.describe_for(attack))
		else: parts.append(effect.describe())
	return " · ".join(parts)
