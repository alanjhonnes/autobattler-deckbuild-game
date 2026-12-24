class_name SkillCopy
extends RefCounted

var id: StringName
var rule: SkillRule

func _init(identity: StringName, preset: SkillRule) -> void:
	id = identity
	rule = preset
