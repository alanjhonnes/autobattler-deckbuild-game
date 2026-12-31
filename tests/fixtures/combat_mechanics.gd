extends RefCounted

## Minimal skill graphs for simulator tests. No catalog or progression entries.
const Branch = preload("res://combat/effects/conditional_effect.gd")
const Indirect = preload("res://combat/effects/indirect_damage_effect.gd")
const Stance = preload("res://combat/effects/stance_effect.gd")
const Rule = preload("res://combat/definitions/triggered_reaction.gd")
const Hook = CombatReaction.Hook
const Stat = EmpowermentModifier.Stat
const Op = EmpowermentModifier.Modifier.Operation
const Poison = preload("res://content/statuses/poison.tres")
const Bleed = preload("res://content/statuses/bleed.tres")
const Freeze = preload("res://content/statuses/freeze.tres")
const Burn = preload("res://content/statuses/burn.tres")

static func stacks(data: StatusDefinition, count: int, amount: int, seconds: float) -> ApplyStatusEffect:
	var effect := ApplyStatusEffect.new()
	effect.status = data
	effect.stack_count = count
	effect.potency = amount
	effect.duration_override = seconds
	return effect

static func prior(data: StatusDefinition, effect: SkillEffect, spend := 0) -> Branch:
	var gate := Branch.new()
	gate.status = data
	gate.effects = [effect]
	gate.consume = spend
	return gate

static func skill(title: String, effect: SkillEffect, timing := SkillDefinition.Timing.WEAPON) -> SkillDefinition:
	var data := SkillDefinition.new()
	data.id = StringName(title.to_snake_case())
	data.title = title
	data.timing = timing
	if timing == SkillDefinition.Timing.WEAPON: data.type_flags = SkillTypeRegistry.bit(&"attack")
	data.effects = [effect]
	if timing == SkillDefinition.Timing.INSTANT:
		data.targets_ally = true
		data.targeting.pattern = TargetSelector.Pattern.SELF
	return data

static func attack(title: String, percent: int, riders: Array[SkillEffect]) -> SkillDefinition:
	var damage := DamageEffect.new()
	damage.weapon_percent = percent
	var hit := HitEffect.new()
	hit.hit = damage
	hit.on_hit = riders
	return skill(title,hit)

static func spell(title: String, amount: int, riders: Array[SkillEffect]) -> SkillDefinition:
	var damage := DamageEffect.new()
	damage.amount = amount
	var hit := HitEffect.new()
	hit.hit = damage
	hit.on_hit = riders
	var data := skill(title,hit,SkillDefinition.Timing.CAST)
	data.cast_time = 0.5
	data.type_flags = SkillTypeRegistry.bit(&"spell")
	data.energy_cost = 1
	return data

static func forked_cut() -> SkillDefinition:
	return attack("Forked Cut",160,[stacks(Bleed,2,2,6),prior(Bleed,stacks(Bleed,1,2,6))])

static func twin_fangs() -> SkillDefinition:
	return attack("Twin Fangs",125,[stacks(Poison,2,3,4),prior(Poison,InterruptActivationEffect.new())])

static func winter() -> SkillDefinition:
	return spell("Winter's Debt",6,[stacks(Freeze,2,0,3)])

static func flashover() -> SkillDefinition:
	return spell("Flashover",8,[stacks(Burn,2,7,2),prior(Freeze,stacks(Burn,1,7,2),1)])

static func stance(title: String, rule: TriggeredReaction) -> SkillDefinition:
	var effect := Stance.new()
	effect.status = StatusDefinition.flag(StringName(title.to_snake_case()))
	effect.status.title = title
	effect.status.category = StatusDefinition.Category.STANCE
	effect.status.stacking = StatusDefinition.Stacking.REFRESH
	effect.status.duration = 6
	effect.status.reactions = [rule]
	return skill(title,effect,SkillDefinition.Timing.INSTANT)

static func adder() -> SkillDefinition:
	var rule := Rule.new()
	rule.key = &"venom"
	rule.trigger = Hook.AFTER_HIT
	rule.required_tags = [GameplayTag.ATTACK]
	rule.recipient = Rule.Role.TARGET
	rule.once_per_action = true
	rule.activation_limit = 2
	rule.effects = [stacks(Poison,1,3,4)]
	return stance("Adder's Patience",rule)

static func salt(source: Rule.AilmentSource) -> SkillDefinition:
	var damage := Indirect.new()
	damage.amount = 8
	var rule := Rule.new()
	rule.key = &"wound"
	rule.trigger = Hook.STATUS_APPLIED
	rule.side = Rule.Side.TARGET
	rule.source = Rule.Role.STATUS_SOURCE
	rule.ailment_source = source
	rule.once_per_action = true
	rule.preserve_on_refresh = true
	rule.activation_limit = 2
	rule.effects = [damage]
	var curse := StatusDefinition.flag(&"wound")
	curse.category = StatusDefinition.Category.CURSE
	curse.stacking = StatusDefinition.Stacking.REFRESH
	curse.duration = 6
	curse.reactions = [rule]
	return skill("Salt the Wound",stacks(curse,1,0,6),SkillDefinition.Timing.CAST)

static func grant(id: StringName, stat: Stat, value: float, operation := Op.FLAT) -> EmpowermentDefinition:
	var bonus := EmpowermentModifier.new()
	bonus.stat = stat
	bonus.operation = operation
	bonus.value = value
	var data := EmpowermentDefinition.new()
	data.title = String(id)
	data.id = id
	data.duration = 8
	data.bonuses = [bonus]
	return data

static func coiled() -> SkillDefinition:
	var data := grant(&"spring",Stat.DAMAGE,2,Op.MULTIPLY)
	data.required_tags = [GameplayTag.ATTACK,GameplayTag.DAMAGE]
	var reward := GrantEmpowermentEffect.new()
	reward.status = data
	var rule := Rule.new()
	rule.key = &"release"
	rule.trigger = Hook.STANCE_ENDED
	rule.conditions = [Rule.Condition.EXPIRED]
	rule.effects = [reward]
	var result := stance("Coiled Spring",rule)
	result.effects.append(GuardEffect.new())
	return result

static func bank() -> SkillDefinition:
	var data := grant(&"bank",Stat.ENERGY_REFUND,0.5)
	data.required_tags = [GameplayTag.SPELL]
	data.description = data.bonuses[0].describe()
	var effect := GrantEmpowermentEffect.new()
	effect.status = data
	var result := skill("Bank the Flame",effect,SkillDefinition.Timing.INSTANT)
	result.energy_cost = 2
	return result

static func hammer() -> SkillDefinition:
	var stun := StatusDefinition.flag(&"Stun")
	stun.stacking = StatusDefinition.Stacking.REFRESH
	stun.duration = 1
	stun.stuns = true
	var gate := Branch.new()
	gate.check = Branch.Check.EMPOWERED
	gate.effects = [stacks(stun,1,0,1)]
	return attack("Oathhammer",200,[gate])
