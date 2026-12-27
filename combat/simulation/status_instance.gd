class_name StatusInstance
extends RefCounted

var definition: StatusDefinition
var source_id: int
var source_hero := ""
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

func snapshot(source: String) -> Dictionary:
	return {"id":String(definition.id),"source":source,"skill":String(skill_id),
		"potency":potency,"elapsed":elapsed,"remaining":remaining,"duration":duration_ticks,"order":order}

static func from_snapshot(data: Dictionary, status: StatusDefinition, source: int) -> StatusInstance:
	var instance := StatusInstance.new(status,source,data.potency,0,data.order)
	instance.source_hero = data.source
	instance.skill_id = StringName(data.skill)
	instance.elapsed = int(data.elapsed)
	instance.duration_ticks = int(data.duration)
	instance.remaining = int(data.remaining)
	instance.timed = instance.duration_ticks > 0
	return instance

static func before(a: StatusInstance, b: StatusInstance) -> bool:
	if a.definition.priority != b.definition.priority:
		return a.definition.priority < b.definition.priority
	return a.order < b.order
