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
	if not hero and skill.timing == SkillDefinition.Timing.WEAPON:
		if skill.weapon:
			costs.append("%.2fs activation" % (skill.weapon.attack_time/skill.weapon_speed))
		else:
			costs.append("Weapon time × %.2f" % (1./skill.weapon_speed))
	else:
		costs.append("%.2fs activation" % (skill.duration(hero) if hero else (skill.cast_time if skill.timing == SkillDefinition.Timing.CAST else 0.)))
	var timing := "%.2fs cooldown  ·  %.2fs aftercast" % [skill.cooldown,skill.aftercast]
	var requirements: String = skill.profession.title if skill.profession else "Shared"
	if skill.weapon:
		requirements += "  ·  " + skill.weapon.title
	var extra := owner if owner else "Available in the party pool"
	if owner:
		extra += "  ·  Manual only" if manual else "  ·  Auto or manual"
	var glossary := PackedStringArray()
	for effect in skill.effects:
		if effect.glossary(): glossary.append(effect.glossary())
		for kind in effect.relationships():
			var status := skill.status_title(effect.relationships()[kind])
			match kind:
				&"produces": glossary.append("Applies %s to the target." % status)
				&"exploits": glossary.append("Grants bonus damage and leaves %s on the target." % status)
				&"consumes": glossary.append("Removes %s from the target to deal bonus damage." % status)
	if hero and (not skill.profession or not hero.primary or hero.primary.id != skill.profession.id):
		requirements = hero.title + "  /  " + requirements
	return {"kind":requirements, "title":skill.title, "icon":skill.visual.duplicate(),
		"cost":"  ·  ".join(costs) + "\n" + timing, "body":summary(skill,rule), "traits":Rows.description(skill),
		"extra":extra,"glossary":"\n".join(glossary)}


static func summary(skill: SkillDefinition, rule: SkillRule) -> String:
	var parts := PackedStringArray()
	if rule and rule.describe(): parts.append(rule.describe())
	for effect in skill.effects:
		if effect.describe(): parts.append(effect.describe())
		for kind in effect.relationships():
			parts.append("%s %s" % [str(kind).capitalize(), skill.status_title(effect.relationships()[kind])])
	if not skill.targeting.label(skill.targets_ally).is_empty():
		parts.append(skill.targeting.label(skill.targets_ally))
	return "  ·  ".join(parts)
