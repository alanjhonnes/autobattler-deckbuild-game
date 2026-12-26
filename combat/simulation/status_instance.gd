class_name StatusInstance
extends RefCounted

var definition: StatusDefinition
var source_id: int
var skill_id: StringName
var potency: int
var elapsed := 0
var remaining: int
var duration_ticks: int
var timed: bool
var order: int

func _init(data: StatusDefinition, source: int, amount: int, seconds: float, sequence: int) -> void:
	definition = data
	source_id = source
	potency = amount
	order = sequence
	reset_duration(seconds)

func reset_duration(seconds: float) -> void:
	timed = seconds > 0
	duration_ticks = BattleState.ticks(seconds)
	remaining = duration_ticks

static func before(a: StatusInstance, b: StatusInstance) -> bool:
	if a.definition.priority != b.definition.priority:
		return a.definition.priority < b.definition.priority
	return a.order < b.order
