@tool
class_name TriggeredReaction
extends Resource

enum Role { OWNER, ACTOR, TARGET, STATUS_SOURCE, ORIGINAL_TARGET }
enum Side { ACTOR, TARGET, EITHER }
enum AilmentSource { UNFILTERED, CASTER, HOSTILE }
enum Condition { LANDED, DAMAGED, SURVIVED, INTERRUPTED, PRESENT, ABSENT, APPLIED, REFRESHED,
	CONSUMED, ENERGY_SPENT, ADRENALINE_SPENT, OTHER_ACTIVATION, CURSED_ENEMY, WEAKER, EXPIRED,
	REPLACED, EMPOWERED }
const End = StatusInstance.EndReason
const END_REASONS := [End.EXPIRED,End.CONSUMED,End.DEPLETED,End.CLEANSED,End.REPLACED]
const AMOUNT_HOOKS := [CombatReaction.Hook.DAMAGE_TAKEN,CombatReaction.Hook.BLOCK,CombatReaction.Hook.KILL,CombatReaction.Hook.AILMENT_TICK,CombatReaction.Hook.HEALTH_CROSSING,CombatReaction.Hook.HIT_RESOLVED,CombatReaction.Hook.AFTER_HIT]
enum TagSubject { ACTION, STATUS, SOURCE_SKILL }
@export var tag_subject := TagSubject.ACTION
@export var self_end_only := false
@export var condition: CombatCondition
@export var key: StringName
@export var trigger: CombatReaction.Hook = CombatReaction.Hook.UNSET
@export var side := Side.ACTOR
@export var source := Role.OWNER
@export var recipient := Role.OWNER
@export var conditions: Array[Condition] = []
@export var status: StatusDefinition
@export var any_tags: Array[StringName] = []
@export var required_tags: Array[StringName] = []
@export var excluded_tags: Array[StringName] = []
@export var effects: Array[SkillEffect] = []
@export var cooldown := 0.0
@export_range(0,1) var health_threshold := 0.5
@export var crossing_up := false
enum Scope { GLOBAL, TARGET, SOURCE, SKILL }
@export var scope := Scope.GLOBAL
@export_range(1,1000) var every := 1
@export var activation_limit := 0
@export var once_per_action := false
@export var preserve_on_refresh := false
## CASTER and HOSTILE restrict STATUS_APPLIED to successful ailment applications.
@export var ailment_source := AilmentSource.UNFILTERED

func accepts(ctx: EffectContext, owner: CombatantState, stack: StatusInstance, result: Variant) -> bool:
	if trigger == CombatReaction.Hook.STATUS_ENDED:
		if not result is StatusInstance or (self_end_only and stack != result): return false
		if status and result.definition.id != status.id: return false
	if trigger == CombatReaction.Hook.HEALTH_CROSSING:
		var boundary: float = health_threshold * result.maximum
		var was_below: bool = result.before < boundary
		var now_below: bool = result.after < boundary
		if not ctx.target_alive() or was_below == now_below or crossing_up != was_below: return false
	var actor := ctx.event_actor(result)
	if not actor and (side == Side.ACTOR or source == Role.ACTOR or recipient == Role.ACTOR): return false
	if side == Side.ACTOR and owner != actor: return false
	if side == Side.TARGET and owner.id != ctx.target_id(): return false
	if ailment_source != AilmentSource.UNFILTERED:
		if not result is StatusApplicationResult or not result.applied: return false
		if result.instance.definition.category != StatusDefinition.Category.AILMENT: return false
		if ailment_source == AilmentSource.CASTER:
			var caster := stack.source_id if stack else owner.id
			if caster < 0 or caster != ctx.actor_id(): return false
		elif not ctx.opposed(): return false
	if tag_subject != TagSubject.ACTION or required_tags or excluded_tags or any_tags:
		var tags := ctx.tags()
		if tag_subject != TagSubject.ACTION:
			var affected: StatusInstance
			if result is StatusInstance: affected = result
			elif result is StatusApplicationResult: affected = result.instance
			elif result is CombatEventContext.HealthChange: affected = result.status
			if not affected: return false
			tags = affected.carried_types if tag_subject == TagSubject.STATUS else affected.source_types
		if not GameplayTag.matches(tags,required_tags,excluded_tags,any_tags): return false
	for filter in conditions:
		match filter:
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
	if condition:
		var event := ctx.reaction_child(result)
		return condition.matches(actor,ctx.target(),event,ctx.condition_roles(owner,stack,result))
	return true

func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if key.is_empty() or trigger == CombatReaction.Hook.UNSET or trigger not in CombatReaction.Hook.values() or side not in Side.values() or recipient not in Role.values() or source not in Role.values():
		errors.append("Invalid trigger key, hook or roles")
	if cooldown < 0 or not is_finite(cooldown) or activation_limit < 0 or every < 1 or scope not in Scope.values(): errors.append("Invalid trigger limits")
	if not GameplayTag.valid(required_tags,excluded_tags,any_tags): errors.append("Conflicting trigger tags")
	if ailment_source not in AilmentSource.values() or (ailment_source != AilmentSource.UNFILTERED and trigger != CombatReaction.Hook.STATUS_APPLIED):
		errors.append("Ailment source requires a status application")
	if (Condition.PRESENT in conditions or Condition.ABSENT in conditions) and not status:
		errors.append("Missing trigger status")
	if Condition.WEAKER in conditions and (effects.is_empty() or not effects[0] is ApplyStatusEffect or not effects[0].status):
		errors.append("Strength comparison requires a status payload")
	if trigger == CombatReaction.Hook.STATUS_ENDED:
		if Condition.EXPIRED in conditions or Condition.REPLACED in conditions or once_per_action:
			errors.append("Status end triggers run for every departure")
	if self_end_only and trigger != CombatReaction.Hook.STATUS_ENDED:
		errors.append("End filters require STATUS_ENDED")
	if condition and not condition.valid(true,trigger in AMOUNT_HOOKS,[],true):
		errors.append("Invalid trigger condition")
	for filter in conditions:
		if filter not in Condition.values(): errors.append("Unknown trigger condition")
	if once_per_action and trigger in [CombatReaction.Hook.DAMAGE_TAKEN,CombatReaction.Hook.BLOCK]:
		errors.append("Damage and block rules always run per event")
	if not is_finite(health_threshold) or health_threshold < 0 or health_threshold > 1: errors.append("Invalid health threshold")
	errors.append_array(SkillDefinition.validate_graph(effects,trigger in AMOUNT_HOOKS))
	return errors
