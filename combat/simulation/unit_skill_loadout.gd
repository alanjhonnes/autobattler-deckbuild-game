class_name UnitSkillLoadout
extends RefCounted

## Adapted from skill-node-roguelike-rpg/scripts/systems/skill/unit_skill_loadout.gd.
var passive: ProfessionDefinition.Passive
var slots: Array[SkillSlotState] = []


func _init(definitions: Array[SkillDefinition]) -> void:
	for skill in definitions:
		slots.append(SkillSlotState.new(skill))


func get_slot(index: int) -> SkillSlotState:
	return slots[index] if index >= 0 and index < slots.size() else null


func advance_cooldowns(ticks: float) -> void:
	for slot in slots:
		slot.advance_cooldown(ticks)
