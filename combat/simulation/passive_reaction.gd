extends CombatReaction

const Passive = preload("res://combat/definitions/passive_definition.gd")
const Kind = Passive.Mechanic
var passive: Passive
var owner_id: int

func _init(data: Passive, owner: int) -> void:
	passive = data
	owner_id = owner

func react(hook: Hook, context: EffectContext, result: Variant) -> void:
	if context.actor_id() != owner_id: return
	match passive.mechanic:
		Kind.ENDURANCE:
			if hook == Hook.ACTION_RESOLVED and result.skill.adrenaline_cost > 0:
				context.for_passive(passive, true).gain_energy(passive.amount * result.skill.adrenaline_cost)
		Kind.OPENING_SHOT:
			if hook == Hook.INTERRUPTED_ENEMY and not context.has_status(&"Mark"):
				context.for_passive(passive).apply_status(preload("res://content/statuses/mark.tres"))
		Kind.BLESSING:
			if hook == Hook.BUFF_APPLIED:
				context.for_passive(passive).heal(passive.amount)
		Kind.HOLD_THE_LINE:
			if hook == Hook.STANCE_STARTED and context.target_status_value(&"Guard") < passive.amount:
				context.for_passive(passive, true).guard(passive.amount)
		Kind.AFTERGLOW:
			if hook == Hook.STANCE_EXPIRED:
				context.for_passive(passive, true).advance_other_cooldowns(result.skill_id if result.skill_id else result.definition.id, passive.amount)
		Kind.SOUL_TITHE:
			if hook == Hook.HIT_RESOLVED and result.amount > 0 and context.cursed_enemy():
				context.for_passive(passive, true).heal(passive.amount)
