extends RefCounted

const Stats = preload("res://combat/simulation/stat_resolver.gd")
const Rows = preload("res://party/attribute_rows.gd")
const SkillStats = preload("res://party/skill_stats.gd")


## Capture strings only. Rebuilding a loadout cannot change a pinned comparison.
static func describe(skill: SkillDefinition, hero: CombatantDefinition, rule: SkillRule, manual: bool, owner := "", stats: Stats = null) -> Dictionary:
	if hero and not stats: stats = Stats.new(hero)
	var costs := PackedStringArray()
	if skill.energy_cost:
		costs.append("%d energy" % skill.energy_cost)
	if skill.adrenaline_cost:
		costs.append("%d adrenaline" % skill.adrenaline_cost)
	if costs.is_empty():
		costs.append("Free")
	var activation: String
	if not hero and skill.timing == SkillDefinition.Timing.WEAPON:
		if skill.weapon:
			var wielder := CombatantDefinition.new()
			wielder.weapon = skill.weapon
			activation = "%.2fs" % skill.duration(wielder)
		else:
			activation = "Weapon × %.2f" % (1./skill.weapon_speed)
	else:
		activation = "%.2fs" % (stats.activation_time(skill) if stats else (skill.cast_time if skill.timing == SkillDefinition.Timing.CAST else 0.))
	costs.append(activation+" activation")
	var timing := "%.2fs cooldown  ·  %.2fs recovery" % [skill.cooldown,skill.aftercast]
	var metrics := {"type":SkillStats.kind(skill),"Energy":skill.energy_cost,"Adrenaline":skill.adrenaline_cost,
		"Activation":activation,"Recovery":skill.aftercast,"Cooldown":skill.cooldown}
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
		"metrics":metrics,"cost":"  ·  ".join(costs) + "\n" + timing, "body":summary(skill,rule,stats), "traits":Rows.description(skill),
		"extra":extra,"glossary":"\n".join(glossary)}


static func summary(skill: SkillDefinition, rule: SkillRule, stats: Stats = null) -> String:
	var parts := PackedStringArray()
	if rule and rule.describe(): parts.append(rule.describe())
	for effect in skill.effects:
		var detail := effect.describe_for(stats.attack_value()) if stats else effect.describe()
		if detail: parts.append(detail)
		for kind in effect.relationships():
			parts.append("%s %s" % [str(kind).capitalize(), skill.status_title(effect.relationships()[kind])])
	if not skill.targeting.label(skill.targets_ally).is_empty():
		parts.append(skill.targeting.label(skill.targets_ally))
	return "  ·  ".join(parts)
