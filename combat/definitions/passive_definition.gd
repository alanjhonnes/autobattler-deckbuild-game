@tool
extends Resource

@export var visual: SkillVisual
@export var id: StringName
@export var title: String
@export_multiline var description: String
@export var reactions: Array[TriggeredReaction] = []

func describe() -> String:
	var values := {}
	for rule in reactions:
		if rule and not rule.effects.is_empty() and rule.effects[0]:
			values[rule.key] = rule.effects[0].display_amount()
	return description.format(values)

func valid() -> bool:
	if id.is_empty() or title.is_empty() or description.is_empty() or reactions.is_empty(): return false
	if visual and not visual.validate().is_empty(): return false
	var keys := {}
	for rule in reactions:
		if not rule or keys.has(rule.key) or not rule.validate().is_empty(): return false
		keys[rule.key] = true
	return true
