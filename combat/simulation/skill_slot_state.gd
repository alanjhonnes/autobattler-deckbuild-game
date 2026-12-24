class_name SkillSlotState
extends RefCounted

var definition: SkillDefinition
var remaining := 0
var binding_id: StringName


func _init(skill: SkillDefinition) -> void:
	definition = skill


func start_cooldown() -> void:
	remaining = BattleState.ticks(definition.cooldown)


func advance_cooldown(ticks: int) -> void:
	remaining = maxi(0, remaining - maxi(0, ticks))


func is_ready() -> bool:
	return remaining == 0
