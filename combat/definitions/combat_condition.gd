class_name CombatCondition
extends Resource

enum Test { AT_LEAST, ABOVE, AT_MOST, BELOW, EQUAL, ALL, ANY, NOT }
@export var test := Test.AT_LEAST
@export var value: CombatValue
@export var threshold := 1.0
## Resource avoids a self-referencing typed array in the script default.
@export var children: Array[Resource] = []

func valid(action_allowed := false, event_allowed := false, path: Array = []) -> bool:
	if self in path or test not in Test.values(): return false
	if test < Test.ALL:
		return children.is_empty() and is_finite(threshold) and value and value.valid(action_allowed,event_allowed)
	if children.is_empty() or (test == Test.NOT and children.size() != 1): return false
	for child in children:
		if not child is CombatCondition or not child.valid(action_allowed,event_allowed,path + [self]): return false
	return true

func snapshot(ctx: EffectContext) -> void:
	if value: ctx.strike_values[value] = value.read(ctx.actor(),ctx.target(),ctx)
	for child in children: child.snapshot(ctx)

func matches(actor: CombatantState, target: CombatantState, ctx: EffectContext = null) -> bool:
	if test == Test.NOT: return not children[0].matches(actor,target,ctx)
	if test in [Test.ALL,Test.ANY]:
		for child in children:
			if child.matches(actor,target,ctx) == (test == Test.ANY): return test == Test.ANY
		return test == Test.ALL
	var amount := value.read(actor,target,ctx)
	match test:
		Test.AT_LEAST: return amount >= threshold
		Test.ABOVE: return amount > threshold
		Test.AT_MOST: return amount <= threshold
		Test.BELOW: return amount < threshold
	return is_equal_approx(amount,threshold)

func statuses(path: Array = []) -> Array[StatusDefinition]:
	var result: Array[StatusDefinition] = []
	if self in path: return result
	if value and value.status: result.append(value.status)
	for child in children:
		if child is CombatCondition: result.append_array(child.statuses(path + [self]))
	return result

func describe() -> String:
	if test < Test.ALL: return "%s %s %s" % [value.describe(),["≥",">","≤","<","="][test],threshold]
	if test == Test.NOT: return "not (" + children[0].describe() + ")"
	var parts := PackedStringArray()
	for child in children: parts.append(child.describe())
	return "(" + (" and " if test == Test.ALL else " or ").join(parts) + ")"
