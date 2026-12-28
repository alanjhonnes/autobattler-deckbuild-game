class_name ReactionState
extends RefCounted

var rule: TriggeredReaction
var activations := 0
var remaining := 0

func _init(data: TriggeredReaction) -> void:
	rule = data

func ready() -> bool:
	return remaining == 0 and (rule.activation_limit == 0 or activations < rule.activation_limit)

func commit() -> void:
	activations += 1
	remaining = BattleState.ticks(rule.cooldown)

func details() -> String:
	var info := PackedStringArray()
	if rule.activation_limit: info.append("%d/%d uses left" % [maxi(0,rule.activation_limit-activations),rule.activation_limit])
	if rule.cooldown: info.append("%.2fs cooldown remaining" % (float(remaining)/BattleState.HZ))
	return " · ".join(info)
