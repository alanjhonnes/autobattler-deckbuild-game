@tool
extends RefCounted

## Owner-supplied metadata for preparation, validation and build previews.
enum Unit { COUNT, WEAPON_PERCENT, SECONDS, PERCENT }
enum Role { DAMAGE, BONUS, HEALING, REDUCTION, STACKS, RATE, DURATION, POTENCY, ACTIVATION, COOLDOWN, ENERGY, ADRENALINE, HITS, ARMOR, ATTACK_BONUS, SPELL_BONUS, PER_UNIT, REFUND }
const LABELS := ["base damage","conditional bonus","healing","reduction","stacks","damage/sec","duration","potency","activation time","cooldown","energy","adrenaline","hits","armor","attack bonus","spell bonus","per unit","energy restored"]
var role: Role

var base: float
var rule: AttributeScaling
var unit: Unit
var parameter: ScalableParameter

func _init(source: ScalableParameter, kind := Unit.COUNT, parameter_role := Role.POTENCY, fallback := 0.0) -> void:
	parameter = source
	base = fallback if parameter_role == Role.DURATION and source.base == -1 else source.base
	rule = source.scaling
	unit = kind
	role = parameter_role

func at_ranks(ranks: Dictionary) -> float:
	if not rule: return base
	# Weapon coefficients retain full precision even for integer attribute rules.
	return rule.apply(base,ranks,unit == Unit.WEAPON_PERCENT or parameter.formula != null)

func tune(ranks: Dictionary, seen: Dictionary) -> void:
	if seen.has(parameter): return
	seen[parameter] = true
	if rule: parameter.base = at_ranks(ranks)
	if parameter.formula:
		for term in parameter.formula.terms:
			if term and not seen.has(term):
				seen[term] = true
				term.tune(ranks)

func label() -> String:
	var suffix: String = ["","% weapon damage","s","%"][unit]
	return "%s (%s%s)" % [LABELS[role],str(base).trim_suffix(".0"),suffix]

func growth() -> PackedStringArray:
	var lines := PackedStringArray()
	if parameter.formula:
		lines.append(label() + parameter.rule_text())
		for term in parameter.formula.terms:
			if term.scaling:
				lines.append_array(term.scaling.growth("on " + term.describe(),"",term.scaling_mode == FormulaTerm.ScalingMode.FIXED))
	if rule:
		var suffix: String = [""," percentage points","s"," percentage points"][unit]
		var subject := label()
		if role == Role.STACKS and absf(rule.add_per_step) == 1:
			subject = subject.replace("stacks","stack")
		lines.append_array(rule.growth(subject,suffix))
	return lines

func describe() -> String:
	match unit:
		Unit.WEAPON_PERCENT, Unit.PERCENT: return rule.describe(base) + "%"
		Unit.SECONDS: return rule.describe(base) + "s"
	return rule.describe(base)

static func rules(values: Array) -> Array[AttributeScaling]:
	var result: Array[AttributeScaling] = []
	for value in values:
		if value.rule: result.append(value.rule)
		if value.parameter.formula:
			for term in value.parameter.formula.terms:
				if term and term.scaling: result.append(term.scaling)
	return result

static func descriptions(values: Array) -> PackedStringArray:
	var result := PackedStringArray()
	for value in values:
		if value.rule: result.append(value.describe())
		if value.parameter.formula:
			for term in value.parameter.formula.terms:
				if term.scaling: result.append(term.scaling.describe(term.coefficient) + " × " + term.value.describe())
	return result

static func errors(values: Array) -> PackedStringArray:
	var result := PackedStringArray()
	for binding in values:
		if not is_finite(binding.base): result.append("Invalid parameter base")
	for rule in rules(values):
		if not rule.valid(): result.append("Invalid attribute scaling")
	return result
