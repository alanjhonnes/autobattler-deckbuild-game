extends RefCounted

const Modifier = preload("res://combat/definitions/stat_modifier.gd")
const Stat = CombatStat.Type
const Op = Modifier.Operation
const Tips = preload("res://app/tooltip_content.gd")

func mod(key: CombatStat.Type, operation: Modifier.Operation, value: float, priority := 0) -> Modifier:
	var entry := Modifier.new()
	entry.stat = key
	entry.operation = operation
	entry.value = value
	entry.priority = priority
	return entry

func _override_preview(t) -> void:
	var status := StatusDefinition.flag(&"override_test")
	var entry := mod(Stat.ATTACK,Op.OVERRIDE,42,3)
	status.stat_modifiers.append(entry)
	var effect := StatusInstance.new(status,0,0,5.0,1)
	var label := "Override attack to 42 (priority 3)"
	t.check(status.modifier_summary(3) == label and status.multiplier_summary(1) == label,"Stacks do not multiply overrides")
	var tip := Tips.status_info(effect,3,0,SkillVisual.new())
	t.check(tip.body == label,"Override-only tooltip omits per-stack repetition")
	status.stat_modifiers.append(mod(Stat.ARMOR,Op.FLAT,5))
	tip = Tips.status_info(effect,3,0,SkillVisual.new())
	t.check(tip.body.count(label) == 1 and "Per stack  ·  +5 armor" in tip.body and "+15 armor" in tip.body,"Mixed tooltip repeats only stackable amounts")
	entry.value_parameter = ScalableParameter.new(12.5)
	entry.priority = -2
	t.check("Override attack to 12.5 (priority -2)" in status.modifier_summary(),"Override reads parameter and signed priority")
	entry.stat = Stat.BLOCK_CHANCE
	entry.value_parameter.base = 0.25
	t.check("25%" in status.modifier_summary(),"Chance overrides use percentage units")

func run(t) -> bool:
	_override_preview(t)
	var data := t.ENCOUNTER.party[0].duplicate() as CombatantDefinition
	data.weapon = data.equipment.duplicate(true)
	data.weapon.stat_modifiers.append(mod(Stat.ATTACK, Op.FLAT, 5))
	var hero := CombatantState.new(data, 0, false)
	var buff := StatusDefinition.flag(&"boost")
	buff.stat_modifiers = [mod(Stat.ATTACK, Op.INCREASED, 0.3), mod(Stat.ATTACK, Op.MULTIPLY, 1.5),
		mod(Stat.ATTACK, Op.INCREASED, 0.2), mod(Stat.ARMOR, Op.OVERRIDE, 40, 3)]
	hero.apply_status(buff, 0)
	t.check(hero.stats.attack_value() == 33.75, "flat before additive percentages and independent multiplier")
	var trace := hero.stats.breakdown(Stat.ATTACK)
	t.check(trace.base == 10 and trace.flat_total == 15 and trace.sources.size() == 4 and trace.value == hero.stats.attack_value(), "breakdown reconciles equipment and buffs")
	var curse := StatusDefinition.flag(&"curse")
	curse.stat_modifiers = [mod(Stat.ARMOR, Op.OVERRIDE, 5, 2), mod(Stat.BLOCK_CHANCE, Op.FLAT, 1.4)]
	hero.apply_status(curse, 0)
	t.check(hero.stats.get_value(Stat.ARMOR) == 40 and hero.stats.get_value(Stat.BLOCK_CHANCE) == 1, "priority then bounds")
	trace = hero.stats.breakdown(Stat.ARMOR)
	t.check(trace.sources[trace.override_index].id == buff.id and trace.value == 40, "breakdown identifies winning override")
	hero.remove_status(buff.id)
	t.check(hero.stats.get_value(Stat.ARMOR) == 5 and hero.stats.attack_value() == 15, "removing one source preserves others")
	hero.clear_temporary()
	t.check(hero.stats.get_value(Stat.ARMOR) == 90, "temporary overrides clear")
	var pools := StatusDefinition.flag(&"capacity")
	pools.stat_modifiers = [mod(Stat.MAX_HEALTH, Op.FLAT, 10), mod(Stat.MAX_ENERGY, Op.MULTIPLY, 2),
		mod(Stat.MAX_ADRENALINE, Op.FLAT, 1), mod(Stat.ENERGY_REGEN, Op.INCREASED, 0.5)]
	hero.apply_status(pools, 0)
	t.check(hero.health == 190 and hero.max_health == 200 and hero.energy == 50 and hero.max_energy == 100 and hero.max_adrenaline == 4, "capacity is separate from current pools")
	for tick in 60: hero.advance()
	t.check(is_equal_approx(hero.energy, 53), "modified regen advances at simulation rate")
	hero.health = 200
	hero.adrenaline = 4
	hero.remove_status(pools.id)
	t.check(hero.health == 190 and hero.energy == 50 and hero.adrenaline == 3, "shrinking caps clamp excess")
	var sim: BattleSimulation = t.battle()
	hero = sim.state.units[0]
	hero.apply_status(preload("res://content/statuses/berserkers_fury.tres"), 0)
	var rule := hero.definition.priorities[0]
	var tip := Tips.describe(rule.skill, hero.definition, rule, false, "", hero.stats)
	var context := EffectContext.new(0, hero, sim.state.units[3], rule.skill, sim.events)
	rule.skill.effects[0].resolve(context)
	t.check(context.damage == 41 and tip.body.contains("41 damage +47") and Tips.describe(rule.skill, hero.definition, rule, false).body.contains("31 damage +36"), "live preview agrees with impact, base preview isolated")
	hero.apply_status(preload("res://content/statuses/hunters_fury.tres"), 0)
	tip = Tips.describe(rule.skill, hero.definition, rule, false, "", hero.stats)
	t.check(tip.cost.contains("%.2fs activation" % hero.activation_time(rule.skill)) and hero.activation_time(rule.skill) < 1, "live weapon timing")
	t.check(tip.metrics.Activation=="%.2fs" % hero.activation_time(rule.skill) and tip.metrics.type=="Attack","activation icon uses live timing")
	t.check(tip.metrics.Recovery==rule.skill.aftercast and tip.metrics.Cooldown==rule.skill.cooldown,"recovery and cooldown remain separate")
	t.check(tip.metrics.Energy==rule.skill.energy_cost and tip.metrics.Adrenaline==rule.skill.adrenaline_cost,"resource costs match the equipped skill")
	t.check(Tips.SkillStats.kind(preload("res://content/skills/berserkers_fury.tres"))=="Stance","identify a stance by its effect")
	t.check(Tips.SkillStats.kind(preload("res://content/skills/life_flask.tres"))=="Instant","instant heal is not a stance")
	t.check(Tips.SkillStats.kind(preload("res://content/skills/fireball.tres"))=="Spell","cast skill type")
	hero.apply_status(preload("res://content/statuses/arcane_acceleration.tres"), 0)
	t.check(hero.stats.cooldown_seconds(1080) == 15 and hero.stats.cooldown_seconds(90) == 1, "ETA accounts for accelerated and normal intervals")
	var party := preload("res://expedition/party.gd").new()
	for profession in ["Warrior", "Cleric", "Ranger", "Paladin"]:
		party.recruit(profession)
	var reserve: WeaponDefinition = party.setup.builds.Paladin.equipped.duplicate(true)
	reserve.stat_modifiers.append(mod(Stat.MAX_HEALTH, Op.MULTIPLY, 1.5))
	party.setup.builds.Paladin.equipped = reserve
	party.vitals.Paladin = [150, 12, 2]
	party.victory(sim.state, 100)
	t.check(party.vitals.Paladin == [210, 12, 2], "reserve gains equipment-adjusted level growth")
	return true
