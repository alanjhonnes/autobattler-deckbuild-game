@tool
class_name CombatCondition
extends Resource

enum Test { AT_LEAST, ABOVE, AT_MOST, BELOW, EQUAL, ALL, ANY, NOT }
@export var test := Test.AT_LEAST
@export var value: CombatValue
@export var threshold := 1.0
## Resource avoids a self-referencing typed array in the script default.
@export var children: Array[Resource] = []

func valid(action_allowed := false, event_allowed := false, path: Array = [], roles_allowed := false) -> bool:
	if self in path or test not in Test.values(): return false
	if test < Test.ALL:
		return children.is_empty() and is_finite(threshold) and value and value.valid(action_allowed,event_allowed,roles_allowed)
	if children.is_empty() or (test == Test.NOT and children.size() != 1): return false
	for child in children:
		if not child is CombatCondition or not child.valid(action_allowed,event_allowed,path + [self],roles_allowed): return false
	return true

func snapshot(ctx: EffectContext) -> void:
	if value: ctx.strike_values[value] = value.read(ctx.actor(),ctx.target(),ctx)
	for child in children: child.snapshot(ctx)

func matches(actor: CombatantState, target: CombatantState, ctx: EffectContext = null, roles: Dictionary = {}) -> bool:
	return _evaluate(actor,target,ctx,roles) == true

# null means unavailable. Negation must not turn a missing subject into a match.
func _evaluate(actor: CombatantState, target: CombatantState, ctx: EffectContext, roles: Dictionary) -> Variant:
	if test == Test.NOT:
		var result: Variant = children[0]._evaluate(actor,target,ctx,roles)
		return null if result == null else not result
	if test in [Test.ALL,Test.ANY]:
		var missing := false
		for child in children:
			var result: Variant = child._evaluate(actor,target,ctx,roles)
			if result == null: missing = true
			elif result == (test == Test.ANY): return result
		return null if missing else test == Test.ALL
	if value.subject != -1:
		actor = roles.get(value.subject)
		if not actor: return null
		target = actor
	if value.caster and not actor and (value.field < CombatValue.Field.ENERGY_PAID or value.field == CombatValue.Field.QUERY): return null
	if value.field in [CombatValue.Field.ENERGY_PAID,CombatValue.Field.ADRENALINE_PAID] and (not ctx or not ctx.action):
		return null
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
	if value and value.referenced_status(): result.append(value.referenced_status())
	for child in children:
		if child is CombatCondition: result.append_array(child.statuses(path + [self]))
	return result

func describe() -> String:
	if test < Test.ALL:
		var label := value.describe()
		var amount := str(threshold)
		if value.field == CombatValue.Field.HP_RATIO:
			label = label.trim_suffix("hp ratio") + "HP"
			amount = String.num(threshold * 100,2).trim_suffix(".0") + "%"
		return "%s %s %s" % [label,["≥",">","≤","<","="][test],amount]
	if test == Test.NOT: return "not (" + children[0].describe() + ")"
	var parts := PackedStringArray()
	for child in children: parts.append(child.describe())
	return "(" + (" and " if test == Test.ALL else " or ").join(parts) + ")"
