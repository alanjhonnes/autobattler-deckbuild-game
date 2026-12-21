class_name AilmentStack
extends RefCounted

var source_id: int
var damage: int
var remaining: int


func _init(source: int, potency: int, seconds: int) -> void:
	source_id = source
	damage = potency
	remaining = seconds * BattleState.HZ
