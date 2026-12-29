class_name TriggeredReaction
extends Resource

enum Role { OWNER, ACTOR, TARGET, STATUS_SOURCE, ORIGINAL_TARGET }
enum Side { ACTOR, TARGET, EITHER }
enum AilmentSource { UNFILTERED, CASTER, HOSTILE }
enum Condition { LANDED, DAMAGED, SURVIVED, INTERRUPTED, PRESENT, ABSENT, APPLIED, REFRESHED,
	CONSUMED, ENERGY_SPENT, ADRENALINE_SPENT, OTHER_ACTIVATION, CURSED_ENEMY, WEAKER, EXPIRED,
	REPLACED, EMPOWERED }
@export var key: StringName
@export var trigger: CombatReaction.Hook = CombatReaction.Hook.UNSET
@export var side := Side.ACTOR
@export var source := Role.OWNER
@export var recipient := Role.OWNER
@export var conditions: Array[Condition] = []
@export var status: StatusDefinition
@export var required_tags: Array[StringName] = []
@export var excluded_tags: Array[StringName] = []
@export var effects: Array[SkillEffect] = []
@export var cooldown := 0.0
@export var activation_limit := 0
@export var once_per_action := false
@export var preserve_on_refresh := false
## CASTER and HOSTILE restrict STATUS_APPLIED to successful ailment applications.
@export var ailment_source := AilmentSource.UNFILTERED

func accepts(ctx: EffectContext, owner: CombatantState, stack: StatusInstance, result: Variant) -> bool:
	if side == Side.ACTOR and owner.id != ctx.actor_id(): return false
	if side == Side.TARGET and owner.id != ctx.target_id(): return false
	if ailment_source != AilmentSource.UNFILTERED:
		if not result is StatusApplicationResult or not result.applied: return false
		if result.instance.definition.category != StatusDefinition.Category.AILMENT: return false
		if ailment_source == AilmentSource.CASTER:
			var caster := stack.source_id if stack else owner.id
			if caster < 0 or caster != ctx.actor_id(): return false
		elif not ctx.opposed(): return false
	if not required_tags.is_empty() or not excluded_tags.is_empty():
		if not GameplayTag.matches(ctx.tags(),required_tags,excluded_tags): return false
	for condition in conditions:
		match condition:
			Condition.LANDED:
				if not result is HitResult or not result.landed: return false
			Condition.DAMAGED:
				if not result is HitResult or result.amount <= 0: return false
			Condition.SURVIVED:
				if not ctx.target_alive(): return false
			Condition.INTERRUPTED:
				if trigger != CombatReaction.Hook.INTERRUPTED_ENEMY: return false
			Condition.PRESENT:
				if not ctx.has_status(status.id): return false
			Condition.ABSENT:
				if ctx.has_status(status.id): return false
			Condition.APPLIED:
				if not result is StatusApplicationResult or not result.applied: return false
			Condition.REFRESHED:
				if not result is StatusApplicationResult or not result.refreshed: return false
			Condition.CONSUMED:
				if not result is EmpowermentState or (status and result.definition.id != status.id): return false
			Condition.ENERGY_SPENT:
				if not ctx.action or ctx.action.energy_paid <= 0: return false
			Condition.ADRENALINE_SPENT:
				if not ctx.action or ctx.action.adrenaline_paid <= 0: return false
			Condition.OTHER_ACTIVATION:
				if not ctx.action or (stack and stack.activation_id == ctx.action.activation_id): return false
			Condition.CURSED_ENEMY:
				if not ctx.cursed_enemy(): return false
			Condition.WEAKER:
				var grant := effects[0] as ApplyStatusEffect
				if ctx.target_status_value(grant.status.id) >= grant.strength(): return false
			Condition.EXPIRED:
				if not result is StatusInstance or result.end_reason != StatusInstance.EndReason.EXPIRED: return false
			Condition.REPLACED:
				if not result is StatusInstance or result.end_reason != StatusInstance.EndReason.REPLACED: return false
			Condition.EMPOWERED:
				if not ctx.empowered(): return false
	return true

func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if key.is_empty() or trigger == CombatReaction.Hook.UNSET or trigger not in CombatReaction.Hook.values() or side not in Side.values() or recipient not in Role.values() or source not in Role.values():
		errors.append("Invalid trigger key, hook or roles")
	if cooldown < 0 or not is_finite(cooldown) or activation_limit < 0: errors.append("Invalid trigger limits")
	if not GameplayTag.valid(required_tags,excluded_tags): errors.append("Conflicting trigger tags")
	if ailment_source not in AilmentSource.values() or (ailment_source != AilmentSource.UNFILTERED and trigger != CombatReaction.Hook.STATUS_APPLIED):
		errors.append("Ailment source requires a status application")
	if (Condition.PRESENT in conditions or Condition.ABSENT in conditions) and not status:
		errors.append("Missing trigger status")
	if Condition.WEAKER in conditions and (effects.is_empty() or not effects[0] is ApplyStatusEffect or not effects[0].status):
		errors.append("Strength comparison requires a status payload")
	for condition in conditions:
		if condition not in Condition.values(): errors.append("Unknown trigger condition")
	errors.append_array(SkillDefinition.validate_graph(effects))
	return errors
