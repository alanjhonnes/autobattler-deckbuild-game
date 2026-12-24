class_name SkillVisual
extends Resource

## Finite rendering motifs are independent of content identity.
@export var motif: StringName = &"cut"
@export var tint := Color("ffe4b5")
@export var power := 0.0
@export var flight := 0
@export var icon: StringName = &"sword"

static func for_skill(skill: SkillDefinition, source: CombatantDefinition) -> SkillVisual:
	if skill == source.basic_attack and source.basic_visual:
		return source.basic_visual
	if skill.follows_weapon and source.equipment:
		return source.equipment.visual
	return skill.visual
