extends RefCounted

const Stats = preload("res://combat/simulation/stat_resolver.gd")
const Rows = preload("res://party/attribute_rows.gd")
const SkillStats = preload("res://party/skill_stats.gd")


static func status_info(effect: StatusInstance, count: int, potency: int, visual: SkillVisual) -> Dictionary:
	var data := effect.definition
	var parts := PackedStringArray()
	if data.description:
		parts.append(data.description.format({"potency":potency,"duration":str(float(effect.duration_ticks)/BattleState.HZ)}))
	for behavior in data.behaviors:
		if behavior is MitigationBehavior:
			var target := "the next hit" if behavior.consume else "each hit"
			parts.append("Blocks up to %d damage from %s." % [potency,target])
		elif behavior is PeriodicDamageBehavior:
			var interval := "second" if behavior.interval == 1 else "%s seconds" % str(behavior.interval)
			var total := " in total" if count > 1 else ""
			parts.append("Deals %d damage%s every %s." % [potency,total,interval])
	var modifiers := data.multiplier_summary(count)
	if modifiers:
		parts.append(modifiers)
		if count > 1: parts.append("Per stack  ·  " + data.multiplier_summary(1))
	for stat in data.modifiers:
		var value: float = data.modifiers[stat] * count
		var label := String(CombatStat.Type.keys()[stat]).replace("_"," ").to_lower()
		match stat:
			CombatStat.Type.BLOCK_CHANCE:
				parts.append("%+d%% chance to block a direct hit and its on-hit effects." % roundi(value*100))
			CombatStat.Type.ATTACK_SPEED, CombatStat.Type.CAST_SPEED, CombatStat.Type.WEAPON_DAMAGE, CombatStat.Type.RECHARGE_RATE:
				if stat == CombatStat.Type.RECHARGE_RATE: label = "cooldown recharge rate"
				parts.append("%+d%% %s" % [roundi(value*100),label])
			_:
				parts.append("%+d %s" % [roundi(value),label])
	var kind := String(StatusDefinition.Category.keys()[data.category]).capitalize()
	if count > 1: kind += "  ·  %d stacks" % count
	return {"kind":kind,"title":data.title,"body":"\n".join(parts),"icon":visual.duplicate()}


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
