class_name SkillSlotState
extends RefCounted

var definition: SkillDefinition
var remaining := 0
var _fraction := 0.0
## Saved cooldowns use ticks, including any partial tick earned by faster recharge.
var work_remaining: float:
	get: return remaining - _fraction
	set(value):
		remaining = ceili(value)
		_fraction = remaining - value

var resolving := false
var binding_id: StringName


func _init(skill: SkillDefinition) -> void:
	definition = skill


var _tags: Array[StringName] = []

func tags() -> Array[StringName]:
	if _tags.is_empty(): _tags = definition.gameplay_tags(binding_id == &"basic")
	return _tags

func start_cooldown() -> void:
	_fraction = 0.0
	remaining = BattleState.ticks(definition.cooldown)


func advance_cooldown(ticks: float) -> void:
	if remaining == 0: return
	_fraction += maxf(0.0, ticks)
	var whole := floori(_fraction)
	remaining = maxi(0, remaining - whole)
	_fraction = _fraction - whole if remaining else 0.0


func is_ready() -> bool:
	return remaining == 0 and not resolving
