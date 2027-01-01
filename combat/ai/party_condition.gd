@tool
extends AICondition

## Check living party members even for skills that must target the caster.
@export var enemies := false
@export var minimum := 1
@export var condition: CombatCondition
## A single match here also satisfies the rule, regardless of the group count.
@export var any_match: CombatCondition
@export var any_equipped: EquippedSkillCondition

func matches(actor: CombatantState, _target: CombatantState, state: BattleState) -> bool:
	var total := 0
	for unit in state.units:
		if unit.health <= 0 or (unit.hostile != actor.hostile) != enemies: continue
		if any_match and any_match.matches(actor,unit): return true
		if any_equipped and any_equipped.matches(unit,unit,state): return true
		if condition and not condition.matches(actor,unit): continue
		total += 1
		if total >= minimum: return true
	return false

func validate() -> PackedStringArray:
	if minimum < 1 or (condition and not condition.valid()) or (any_match and not any_match.valid()):
		return PackedStringArray(["Invalid party check"])
	if any_equipped: return any_equipped.validate()
	return PackedStringArray()

func referenced_statuses() -> Array[StatusDefinition]:
	var refs: Array[StatusDefinition] = []
	if condition: refs.append_array(preload("res://combat/definitions/status_usage.gd").condition_statuses(condition))
	if any_match: refs.append_array(preload("res://combat/definitions/status_usage.gd").condition_statuses(any_match))
	return refs

func describe() -> String:
	var label := "enemies" if enemies else "allies"
	var text := "At least %d living %s" % [minimum,label]
	if condition: text += " with " + condition.describe()
	if any_match: text += " or any with " + any_match.describe()
	if any_equipped: text += " or any with " + any_equipped.describe()
	return text
