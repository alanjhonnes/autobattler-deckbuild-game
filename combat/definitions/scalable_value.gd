extends RefCounted

## Short-lived binding to a field on a private skill or effect copy.
## Keep the typed assignment with its owner, without property paths or indices.
enum Unit { COUNT, WEAPON_PERCENT, SECONDS, PERCENT }
enum Role { DAMAGE, BONUS, HEALING, REDUCTION, STACKS, RATE, DURATION, POTENCY, ACTIVATION, COOLDOWN }
const LABELS := ["base damage","conditional bonus","healing","reduction","stacks","damage/sec","duration","potency","activation time","cooldown"]
var role: Role

var base: float
var rule: AttributeScaling
var unit: Unit
var _write: Callable

func _init(value: float, scaling: AttributeScaling, write: Callable, kind := Unit.COUNT, parameter := Role.POTENCY) -> void:
	base = value
	rule = scaling
	_write = write
	unit = kind
	role = parameter

func at_ranks(ranks: Dictionary) -> float:
	if not rule: return base
	# Weapon coefficients retain full precision even for integer attribute rules.
	return base * rule.multiplier(ranks) if unit == Unit.WEAPON_PERCENT else rule.apply(base, ranks)

func tune(ranks: Dictionary) -> void:
	if rule: _write.call(at_ranks(ranks))

func label() -> String:
	var suffix: String = ["","% weapon damage","s","%"][unit]
	return "%s (%s%s)" % [LABELS[role],str(base).trim_suffix(".0"),suffix]

func describe() -> String:
	match unit:
		Unit.WEAPON_PERCENT, Unit.PERCENT: return rule.describe(base) + "%"
		Unit.SECONDS: return rule.describe(base) + "s"
	return rule.describe(base)

static func rules(values: Array) -> Array[AttributeScaling]:
	var result: Array[AttributeScaling] = []
	for value in values:
		if value.rule: result.append(value.rule)
	return result

static func descriptions(values: Array) -> PackedStringArray:
	var result := PackedStringArray()
	for value in values:
		if value.rule: result.append(value.describe())
	return result

static func errors(values: Array) -> PackedStringArray:
	var result := PackedStringArray()
	for rule in rules(values):
		if not rule.valid(): result.append("Invalid attribute scaling")
	return result
