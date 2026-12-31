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
	if skill.energy_cost or skill.energy_cost_parameter.formula: metrics.Energy = number(skill.energy_cost_parameter.base) + skill.energy_cost_parameter.rule_text()
	if skill.adrenaline_cost or skill.adrenaline_cost_parameter.formula: metrics.Adrenaline = number(skill.adrenaline_cost_parameter.base) + skill.adrenaline_cost_parameter.rule_text()
	if metrics.is_empty(): metrics.Free = "0"
	var activation := skill.cast_time if skill.cast_time_parameter.formula else stats.activation_time(skill)
	metrics.Activation = tag(role_index(Value.Role.ACTIVATION),number(activation)+"s") + skill.cast_time_parameter.rule_text()
	metrics.Cooldown = tag(role_index(Value.Role.COOLDOWN),number(skill.cooldown)+"s") + skill.cooldown_parameter.rule_text()
	if skill.aftercast: metrics.Recovery = number(skill.aftercast)+"s"
	var parts := PackedStringArray()
	var recovery := []
	for effect in skill.effects:
		if effect is HitEffect:
			recovery.append_array(effect.on_damage_self)
	var direct := skill.all_effects()
	var by_effect := {}
	var indices := {}
	var successes := {}
	var index := skill.scalable_values().size()
	var needs_links := false
	for effect in direct:
		if effect is ApplyStatusEffect and effect.status and effect.status.description_values:
			needs_links = true
		if effect is InterruptActivationEffect:
			for payload in effect.on_interrupt: successes[payload] = true
	if needs_links:
		# Match SkillDefinition.bindings() order, including reaction payloads.
		var cursor := index
		for effect in skill.all_effects(true):
			var bindings := effect.scalable_values()
			by_effect[effect] = bindings
			for binding in bindings:
				if not indices.has(binding.parameter): indices[binding.parameter] = cursor
				cursor += 1
	for effect in direct:
		var bindings: Array[Value] = by_effect[effect] if needs_links else effect.scalable_values()
		if not effect is HitEffect:
			var line: String = effect.summary() if effect is InterruptActivationEffect else effect.describe_for(attack)
			# The flat traversal below already prints each child effect.
			if effect is TargetedEffect: line = effect.target_label()
			if effect in recovery and effect is HealEffect and effect.basis == HealEffect.HealBasis.FLAT and not effect.amount_formula:
				line = "Heal self for %d HP on a damaging hit" % effect.amount
			if effect is DamageEffect and not effect.amount_formula:
				line = tag(index,str(effect.damage_for(attack))) + " damage"
				if effect.bonus_status:
					line += " + " + tag(index+1,str(effect.bonus_for(attack))) + " vs " + effect.bonus_status.title
			elif effect is ApplyStatusEffect and effect.status and effect.status.description_values:
				# Link the actual parameters, including nested reactions with equal values.
				var status: StatusDefinition = effect.status
				var detail := status.description_template
				for i in status.description_values.size():
					var parameter := status.description_values[i]
					var value_index: int = indices.get(parameter,-1)
					var text := number(parameter.base)
					if value_index >= 0: text = tag(value_index,text)
					detail = detail.replace("{%d}" % i,text)
				line = line.replace(status.description,detail)
				for i in bindings.size():
					if bindings[i].role == Value.Role.DURATION and bindings[i].rule:
						var time := number(bindings[i].base) + "s"
						line = line.replace(time,tag(index+i,time))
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
			if line: parts.append("On success: " + line if successes.has(effect) else line)
		index += bindings.size()
	var target := skill.targeting.label(skill.targets_ally)
	if target: parts.append(target)
	description = "  ·  ".join(parts)

func role_index(role: Value.Role) -> int:
	return values.find_custom(func(binding): return binding.role == role)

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
