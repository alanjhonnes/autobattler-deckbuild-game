class_name ActiveAction
extends RefCounted

var activation_id := 0
var binding_id: StringName
var energy_paid := 0
var adrenaline_paid := 0
var modifiers := ActionExecutionModifiers.new()
var result := ActionResult.new()
var tags: Array[StringName] = []
var slot: SkillSlotState
var skill: SkillDefinition
var target_id: int
var target_ids: Array[int] = []
var started: int
var due: int
var aftercast_ticks: int
## Each live listener has its own budget across every recipient and nested effect.
var fired_rules := {}


func _init(selected: SkillSlotState, target: int, tick: int, duration: float) -> void:
	slot = selected
	binding_id = selected.binding_id
	skill = selected.definition
	target_id = target
	target_ids.append(target)
	started = tick
	due = tick + BattleState.ticks(duration)
	aftercast_ticks = BattleState.ticks(skill.aftercast)
