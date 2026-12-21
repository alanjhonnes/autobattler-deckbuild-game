extends RefCounted

const Rows = preload("res://party/attribute_rows.gd")


## Capture strings only. Rebuilding a loadout cannot change a pinned comparison.
static func describe(skill: SkillDefinition, hero: CombatantDefinition, rule: SkillRule, manual: bool, owner := "") -> Dictionary:
	var costs := PackedStringArray()
	if skill.energy_cost:
		costs.append("%d energy" % skill.energy_cost)
	if skill.adrenaline_cost:
		costs.append("%d adrenaline" % skill.adrenaline_cost)
	if costs.is_empty():
		costs.append("Free")
	costs.append("%.2fs activation" % skill.duration(hero))
	var timing := "%.2fs cooldown  ·  %.2fs aftercast" % [skill.cooldown,skill.aftercast]
	var requirements := skill.profession if skill.profession else "Shared"
	if skill.weapon:
		requirements += "  ·  " + skill.weapon
	var extra := owner if owner else "Available in the party pool"
	if owner:
		extra += "  ·  Manual only" if manual else "  ·  Auto or manual"
	var glossary := PackedStringArray()
	for effect in skill.effects:
		if effect is PoisonEffect:
			glossary.append("Poison deals %d damage per second for %d seconds per stack." % [effect.damage_per_second,effect.seconds])
		if effect is CleanseEffect:
			glossary.append("Each Poison stack has its own damage and duration.")
		if effect is InterruptActivationEffect:
			glossary.append("Interrupt before the target finishes casting. Its skill goes on cooldown.")
		for kind in effect.relationships():
			var status: String = effect.relationships()[kind]
			match kind:
				&"produces": glossary.append("Applies %s to the target." % status)
				&"exploits": glossary.append("Grants bonus damage and leaves %s on the target." % status)
				&"consumes": glossary.append("Removes %s from the target to deal bonus damage." % status)
	if hero.title != skill.profession:
		requirements = hero.title + "  /  " + requirements
	return {"kind":requirements, "title":skill.title, "icon":skill.id,
		"cost":"  ·  ".join(costs) + "\n" + timing, "body":summary(skill,rule), "traits":Rows.description(skill),
		"extra":extra,"glossary":"\n".join(glossary)}


static func summary(skill: SkillDefinition, rule: SkillRule) -> String:
	var parts := PackedStringArray()
	for effect in skill.effects:
		if effect is GuardEffect:
			parts.append("Self −%d next hit" % effect.reduction)
		elif effect is DamageEffect:
			parts.append("%d damage" % effect.amount + (" to all enemies" if skill.pattern == SkillDefinition.Pattern.ALL else ""))
			if effect.bonus > 0:
				parts.append("+%d" % effect.bonus)
		elif effect is PoisonEffect:
			parts.append("%d/s for %ds" % [effect.damage_per_second,effect.seconds])
		elif effect is HealEffect and skill.pattern == SkillDefinition.Pattern.ALL:
			parts.append("Heal all allies for %d HP" % effect.amount)
		elif effect is HealEffect:
			parts.append("Lowest HP at ≤ %.0f%%  ·  Restore %d HP" % [rule.max_health_ratio*100,effect.amount])
		elif effect is CleanseEffect:
			parts.append("Remove up to %d newest Poison stacks" % effect.stacks)
		elif effect is ProtectionEffect:
			parts.append("Front: −%d per hit for %.1fs" % [effect.reduction,effect.duration])
		elif effect is InterruptActivationEffect:
			parts.append("Interrupts a charged attack")
		for kind in effect.relationships():
			parts.append("%s %s" % [str(kind).capitalize(),effect.relationships()[kind]])
	return "  ·  ".join(parts)
