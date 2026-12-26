class_name StatusInstance
extends RefCounted

var definition: StatusDefinition
var source_id: int
var skill_id: StringName
var potency: int
var elapsed := 0
var remaining: int
var timed: bool
var order: int

func _init(data: StatusDefinition, source: int, amount: int, seconds: float, sequence: int) -> void:
	definition = data
	source_id = source
	potency = amount
	timed = seconds > 0
	remaining = BattleState.ticks(seconds)
	order = sequence

static func before(a: StatusInstance, b: StatusInstance) -> bool:
	if a.definition.priority != b.definition.priority:
		return a.definition.priority < b.definition.priority
	return a.order < b.order
