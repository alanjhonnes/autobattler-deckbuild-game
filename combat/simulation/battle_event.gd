class_name BattleEvent
extends RefCounted

## Values only. Views never need to retain the originating battle.
var tick: int
var actor_id: int
var target_id: int
var skill: String
var kind: StringName
var amount := 0
var bonus := 0
var manual := false
var guard_used := false
var blocked := 0
var protection_source := -1
var guard_blocked := 0
var detail := ""
var energy := 0
var adrenaline := 0


func _init(time: int, actor: int, target: int, title: String, type: StringName) -> void:
	tick = time
	actor_id = actor
	target_id = target
	skill = title
	kind = type


func values() -> Array:
	return [tick, actor_id, target_id, skill, kind, amount, bonus, blocked, protection_source, guard_blocked, manual, guard_used, detail, energy, adrenaline]
