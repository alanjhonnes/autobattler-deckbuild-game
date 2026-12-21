class_name ActiveAction
extends RefCounted

var slot: SkillSlotState
var skill: SkillDefinition
var target_id: int
var target_ids: Array[int] = []
var started: int
var due: int
var aftercast_ticks: int


func _init(selected: SkillSlotState, target: int, tick: int, duration: float) -> void:
	slot = selected
	skill = selected.definition
	target_id = target
	target_ids.append(target)
	started = tick
	due = tick + BattleState.ticks(duration)
	aftercast_ticks = BattleState.ticks(skill.aftercast)
