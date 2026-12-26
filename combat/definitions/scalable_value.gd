extends RefCounted

## Short-lived binding to a field on a private skill or effect copy.
## Keep the typed assignment with its owner, without property paths or indices.
enum Unit { COUNT, WEAPON_PERCENT, SECONDS }

var base: float
var rule: AttributeScaling
var unit: Unit
var _write: Callable

func _init(value: float, scaling: AttributeScaling, write: Callable, kind := Unit.COUNT) -> void:
	base = value
	rule = scaling
	_write = write
	unit = kind

func tune(ranks: Dictionary) -> void:
	if not rule: return
	# Weapon coefficients retain full precision even for integer attribute rules.
	var value := base * rule.multiplier(ranks) if unit == Unit.WEAPON_PERCENT else rule.apply(base, ranks)
	_write.call(value)

func describe() -> String:
	match unit:
		Unit.WEAPON_PERCENT: return rule.describe(base) + "%"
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
