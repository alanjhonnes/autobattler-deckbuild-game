class_name ActionExecutionModifiers
extends RefCounted

## Only detached numbers and version tokens survive preview. No live grant references.
const Stat = EmpowermentModifier.Stat
const Operation = EmpowermentModifier.Modifier.Operation
var matches: Dictionary[StringName, int] = {}
var _values: Dictionary[int, Parts] = {}

# Use scalar floats throughout. Vector3 uses single precision in standard builds,
# which can move an exact half point below the rounding boundary.
class Parts:
	var flat := 0.0
	var increased := 0.0
	var multiplier := 1.0

func include(grant: EmpowermentState) -> void:
	matches[grant.definition.id] = grant.version
	include_bonuses(grant.bonuses)

func include_bonuses(bonuses: Array[EmpowermentModifier]) -> void:
	for bonus in bonuses:
		if not _values.has(bonus.stat): _values[bonus.stat] = Parts.new()
		var parts := _values[bonus.stat]
		match bonus.operation:
			Operation.FLAT: parts.flat += bonus.value
			Operation.INCREASED: parts.increased += bonus.value
			Operation.MULTIPLY: parts.multiplier *= bonus.value

func apply(stat: Stat, base: float) -> float:
	if not _values.has(stat): return base
	var parts := _values[stat]
	var value := (base + parts.flat) * (1.0 + parts.increased) * parts.multiplier
	return maxf(0, value) if is_finite(value) else base

func affects(stat: Stat) -> bool:
	return _values.has(stat) or _values.has(Stat.OUTPUT)

func magnitude(stat: Stat, base: float) -> int:
	return roundi(apply(stat, apply(Stat.OUTPUT, base)))

## Combine refunds before rounding. Never pay back more than the action cost.
func energy_refund(paid: int) -> int:
	# A decimal fraction such as 0.29 can be a hair below a whole energy point.
	return floori(paid * minf(1.0,apply(Stat.ENERGY_REFUND,0)) + 1e-9)

func duration(base: float) -> float:
	if base <= 0 or not is_finite(base): return base
	return base / maxf(0.01, apply(Stat.SPEED,1.0))
