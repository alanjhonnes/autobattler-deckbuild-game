extends SkillEffect

enum Mode { VIGOR, MERCY, RETRIBUTION, MEND, STEAL, REFUND }
@export var mode := Mode.VIGOR

func resolve(ctx: EffectContext) -> void:
	var actor := ctx.actor()
	match mode:
		Mode.REFUND:
			ctx.linked(ctx.trigger_result,true).gain_energy(5)
		Mode.VIGOR:
			actor.adrenaline = mini(actor.max_adrenaline, actor.adrenaline + ctx.battle.living(not actor.hostile).size())
		Mode.MERCY:
			ctx.heal(60 if ctx.target().health_ratio() < 0.35 else 30)
		Mode.RETRIBUTION:
			var amount := 25
			for id in ctx.battle.living(actor.hostile):
				if ctx.battle.unit(id).health_ratio() < 1.0: amount += 10
			ctx.after_hit(ctx.hit(amount,0,&""))
		Mode.MEND:
			var lowest := actor
			for id in ctx.battle.living(actor.hostile):
				var ally := ctx.battle.unit(id)
				if ally.health_ratio() < lowest.health_ratio(): lowest = ally
			if lowest.health_ratio() < 1.0:
				var child := ctx.linked(ctx.trigger_result)
				child._target = lowest
				child.heal(2)
		Mode.STEAL:
			var stolen := ctx.indirect_damage(5)
			if stolen > 0: ctx.heal_actor(stolen)

func gameplay_tags() -> Array[StringName]:
	if mode == Mode.MERCY or mode == Mode.MEND: return [GameplayTag.HEALING]
	if mode == Mode.RETRIBUTION or mode == Mode.STEAL: return [GameplayTag.DAMAGE]
	return []

func describe() -> String:
	return ["Gain 1 adrenaline per living enemy", "Heal 30 HP, doubled below 35% HP",
		"Deal 25 damage plus 10 per injured living ally", "Heal the most injured ally for 2 HP",
		"Steal up to 5 HP", "Recover 5 energy on interrupt"][mode]
