extends RefCounted

const Value = SkillDefinition.Value
const Build = preload("res://party/profession_build.gd")
var skill: SkillDefinition
var values: Array[Value]
var ranks: Dictionary
var attack: float
var description: String
var metrics := {}

func _init(base: SkillDefinition, build: Build, stats: CombatantState.Stats) -> void:
	ranks = build.ranks.duplicate()
	attack = stats.attack_value()
	values = base.bindings()
	skill = build.tuned(base)
	if skill.energy_cost: metrics.Energy = str(skill.energy_cost)
	if skill.adrenaline_cost: metrics.Adrenaline = str(skill.adrenaline_cost)
	if metrics.is_empty(): metrics.Free = "0"
	metrics.Activation = tag(0,number(stats.activation_time(skill))+"s")
	metrics.Cooldown = tag(1,number(skill.cooldown)+"s")
	if skill.aftercast: metrics.Recovery = number(skill.aftercast)+"s"
	var parts := PackedStringArray()
	var recovery := []
	for effect in skill.effects:
		if effect is HitEffect:
			recovery.append_array(effect.on_damage_self)
	var index := 2 # Skill timing precedes effects in bindings().
	for effect in skill.all_effects():
		var bindings := effect.scalable_values()
		if not effect is HitEffect:
			var line := effect.describe_for(attack)
			if effect in recovery and effect is HealEffect and effect.basis == HealEffect.HealBasis.FLAT:
				line = "Heal self for %d HP on a damaging hit" % effect.amount
			if effect is PoisonEffect: line = "Poison " + line
			if effect is DamageEffect:
				line = tag(index,str(effect.damage_for(attack))) + " damage"
				if effect.bonus_status:
					line += " + " + tag(index+1,str(effect.bonus_for(attack))) + " vs " + effect.bonus_status.title
			else:
				for i in bindings.size():
					var binding: Value = bindings[i]
					if not binding.rule: continue
					var token := number(binding.base)
					if binding.role == Value.Role.DURATION:
						token = "%.1fs" % binding.base
					var offset := line.find(token)
					if offset >= 0:
						line = line.left(offset)+tag(index+i,token)+line.substr(offset+token.length())
			if line: parts.append(line)
		index += bindings.size()
	var target := skill.targeting.label(skill.targets_ally)
	if target: parts.append(target)
	description = "  ·  ".join(parts)

static func number(n: float) -> String:
	return String.num(n,3).trim_suffix(".0")

func tag(index: int, text: String) -> String:
	if not values[index].rule: return text
	return "[url=%d][color=#73ddc6]%s[/color][/url]" % [index,text]

func sample(index: int, attribute: String, rank: int) -> float:
	var allocation := ranks.duplicate()
	allocation[attribute] = rank
	var binding := values[index]
	var amount := binding.at_ranks(allocation)
	if binding.unit == Value.Unit.WEAPON_PERCENT:
		return roundf(attack * amount / 100.)
	return amount

func series(index: int, attribute: String) -> PackedFloat32Array:
	var points := PackedFloat32Array()
	for rank in Build.MAX_RANK+1:
		points.append(sample(index,attribute,rank))
	return points

func label(index: int) -> String:
	return Value.LABELS[values[index].role].capitalize()

func comparison(index: int, attribute: String, step := 1) -> Dictionary:
	var n := int(ranks.get(attribute,0))
	var current := sample(index,attribute,n)
	var unit := "s" if values[index].unit == Value.Unit.SECONDS else ""
	if values[index].unit == Value.Unit.PERCENT: unit = "%"
	var start := number(current)+unit
	if step == 0: return {"text":start,"change":0}
	if n+step < 0: return {"text":start+"  ·  Min","change":0}
	if n+step > Build.MAX_RANK: return {"text":start+"  ·  Max","change":0}
	var after := sample(index,attribute,n+step)
	if is_equal_approx(current,after): return {"text":start+"  ·  No change","change":0}
	var shorter_is_better := values[index].role in [Value.Role.ACTIVATION,Value.Role.COOLDOWN]
	var gain := (after < current) if shorter_is_better else (after > current)
	var text := "%s → %s%s  (%s%s)" % [start,number(after),unit,"+" if after>current else "",number(after-current)]
	return {"text":text,"change":1 if gain else -1}
