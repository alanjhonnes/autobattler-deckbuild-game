class_name StatusInstance
extends RefCounted

enum EndReason { ACTIVE, EXPIRED, REMOVED, REPLACED, CONSUMED, DEATH, CLEANUP, DEPLETED, CLEANSED }
var end_notified := false
var end_reason := EndReason.ACTIVE
var version := 0
var binding_id: StringName
var activation_id := 0
var triggers: Array[ReactionState] = []

func group() -> StringName:
	return definition.group_for(carried_types)

func reset_triggers(refresh := false) -> void:
	var previous := {}
	if refresh:
		for state in triggers: previous[state.rule.key] = state
	triggers.clear()
	for rule in definition.reactions:
		var state := ReactionState.new(rule)
		if rule.preserve_on_refresh and previous.has(rule.key):
			state.counts = previous[rule.key].counts.duplicate()
			state.activations = previous[rule.key].activations
			state.remaining = previous[rule.key].remaining
		triggers.append(state)

var definition: StatusDefinition
var source_id: int
var source_hero := ""
var skill_id: StringName
var carried_types: Array[StringName] = []
var source_types: Array[StringName] = []
var potency: int
var elapsed := 0
# Position on the shared ailment clock through which damage has been accounted for.
var paid_through := 0
var remaining: int
var duration_ticks: int
var extension_ticks := 0
var timed: bool
var order: int

func _init(data: StatusDefinition, source: int, amount: int, seconds: float, sequence: int) -> void:
	definition = data
	source_id = source
	potency = amount
	order = sequence
	version = sequence
	reset_triggers()
	reset_duration(seconds)

func reset_duration(seconds: float) -> void:
	extension_ticks = 0
	timed = seconds > 0
	duration_ticks = BattleState.ticks(seconds)
	remaining = duration_ticks

func snapshot(source: String, between_fights := false) -> Dictionary:
	var counters := {}
	for trigger in triggers:
		counters[String(trigger.rule.key)] = trigger.snapshot(between_fights)
	return {"source_types":Array(source_types,TYPE_STRING,"",null),"carried_types":Array(carried_types,TYPE_STRING,"",null),
		"trigger_ranks":definition.trigger_ranks.duplicate(),"binding":String(binding_id),"triggers":counters,"id":String(definition.id),"source":source,"skill":String(skill_id),
		"potency":potency,"elapsed":elapsed,"paid_through":paid_through,"remaining":remaining,"duration":duration_ticks,"extension":extension_ticks,"order":order}

static func from_snapshot(data: Dictionary, status: StatusDefinition, source: int, prepared := {}) -> StatusInstance:
	var instance: StatusInstance
	var ranks: Dictionary = data.trigger_ranks
	if not ranks.is_empty() and status.trigger_ranks.is_empty():
		# Scope the cache to one restore. Only definitions are shared across instances.
		var key := [status,JSON.stringify(ranks)]
		if not prepared.has(key):
			var copy := status.duplicate_deep(Resource.DEEP_DUPLICATE_ALL) as StatusDefinition
			copy.trigger_ranks = ranks.duplicate()
			var seen := {}
			for binding in copy.scalable_values(): binding.tune(ranks,seen)
			SkillDefinition.tune_reactions(copy.reactions,ranks,seen)
			prepared[key] = copy
		status = prepared[key]
	if status is EmpowermentDefinition:
		instance = EmpowermentState.new(status,source,data.potency,0,data.order)
		instance.load_bonuses(data)
	else:
		instance = StatusInstance.new(status,source,data.potency,0,data.order)
	instance.binding_id = StringName(data.binding)
	for trigger in instance.triggers:
		var values: Array = data.triggers[String(trigger.rule.key)]
		trigger.activations = int(values[0])
		trigger.remaining = int(values[1])
		if values.size() == 3: trigger.counts = values[2].duplicate()
	instance.source_hero = data.source
	instance.skill_id = StringName(data.skill)
	instance.source_types.assign(data.source_types)
	instance.carried_types.assign(data.carried_types)
	instance.elapsed = int(data.elapsed)
	instance.paid_through = int(data.paid_through)
	instance.duration_ticks = int(data.duration)
	instance.extension_ticks = int(data.extension)
	instance.remaining = int(data.remaining)
	instance.timed = instance.duration_ticks > 0
	return instance

static func before(a: StatusInstance, b: StatusInstance) -> bool:
	if a.definition.priority != b.definition.priority:
		return a.definition.priority < b.definition.priority
	return a.order < b.order
