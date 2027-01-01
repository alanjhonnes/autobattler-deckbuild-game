@tool
extends SkillEffect

## Count living units once at resolution. The injured filter includes the caster.
enum Output { DAMAGE, ADRENALINE }
@export var output := Output.DAMAGE
@export var enemies := false
@export var injured_only := false
@export var base_parameter := ScalableParameter.new(0)
var base: int:
	get: return roundi(base_parameter.base)
	set(value): base_parameter.base = value
@export var per_unit_parameter := ScalableParameter.new(1)
var per_unit: int:
	get: return roundi(per_unit_parameter.base)
	set(value): per_unit_parameter.base = value

func scalable_values() -> Array[Value]:
	return [Value.new(base_parameter,Value.Unit.COUNT,Value.Role.DAMAGE),
		Value.new(per_unit_parameter,Value.Unit.COUNT,Value.Role.PER_UNIT)]

func resolve(ctx: EffectContext) -> void:
	var actor := ctx.actor()
	var total := base_parameter.evaluate_int(ctx)
	var bonus := per_unit_parameter.evaluate_int(ctx)
	var contributors := PackedInt32Array()
	for id in ctx.battle.living(actor.hostile != enemies):
		var member := ctx.battle.unit(id)
		if not injured_only or member.health < member.max_health:
			contributors.append(id)
			total += bonus
	if output == Output.ADRENALINE:
		actor.adrenaline = mini(actor.max_adrenaline, actor.adrenaline + total)
		# The adrenaline award accompanies the preceding heal in the same resolution.
		if ctx.last_health_event and ctx.last_health_event.kind == BattleEvent.HEAL:
			ctx.last_health_event.contributors = contributors
	else:
		ctx.last_health_event = null
		var result := ctx.hit(total,0,&"")
		if ctx.last_health_event: ctx.last_health_event.contributors = contributors
		ctx.after_hit(result)

func gameplay_tags() -> Array[StringName]:
	if output == Output.DAMAGE: return [GameplayTag.DAMAGE]
	return []

func validate() -> PackedStringArray:
	var errors := super.validate()
	if base < 0 or per_unit < 0: errors.append("Negative party effect")
	return errors

func describe() -> String:
	var unit := "enemy" if enemies else "party member"
	if injured_only: unit = "injured " + unit
	var value := "damage" if output == Output.DAMAGE else "adrenaline"
	var initial := "%s%s %s + " % [str(base_parameter.base).trim_suffix(".0"),base_parameter.rule_text(),value] if base or base_parameter.formula else ""
	return initial + "%s%s %s per living %s" % [str(per_unit_parameter.base).trim_suffix(".0"),per_unit_parameter.rule_text(),value,unit]
