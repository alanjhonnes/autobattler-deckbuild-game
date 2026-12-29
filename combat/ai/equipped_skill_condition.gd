class_name EquippedSkillCondition
extends AICondition

@export var required_tags: Array[StringName] = []
@export var excluded_tags: Array[StringName] = []

func matches(actor: CombatantState, _target: CombatantState, _state: BattleState) -> bool:
	for slot in actor.loadout.slots:
		if slot.binding_id != &"basic" and GameplayTag.matches(slot.tags(),required_tags,excluded_tags):
			return true
	return false

func validate() -> PackedStringArray:
	if required_tags.is_empty() or not GameplayTag.valid(required_tags,excluded_tags):
		return PackedStringArray(["Missing or conflicting equipped skill tags"])
	return PackedStringArray()

func describe() -> String:
	var tags := " + ".join(required_tags)
	if excluded_tags: tags += " excluding " + ", ".join(excluded_tags)
	return "Requires an equipped skill with " + tags
