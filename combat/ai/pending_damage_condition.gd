@tool
extends AICondition

@export var ailment: StatusDefinition
@export var minimum := 1

func matches(actor: CombatantState, target: CombatantState, state: BattleState) -> bool:
	return matches_slot(actor,target,state,null)

func matches_slot(actor: CombatantState, target: CombatantState, _state: BattleState, slot: SkillSlotState) -> bool:
	var delay := BattleState.ticks(ActionRules.preview(actor,slot).duration) if slot else 0
	var pending := 0
	for stack in target.status_index.matching(ailment.id):
		if stack.remaining <= delay: continue
		for behavior in stack.definition.behaviors:
			if behavior is PeriodicDamageBehavior: pending += behavior.pending_damage(stack)
	return pending >= mini(minimum,target.health)

func validate() -> PackedStringArray:
	if not ailment or minimum < 1: return PackedStringArray(["Invalid pending damage check"])
	return PackedStringArray()

func referenced_statuses() -> Array[StatusDefinition]:
	return [ailment]

func describe() -> String:
	return "At least %d pending %s damage or lethal" % [minimum,ailment.title]
