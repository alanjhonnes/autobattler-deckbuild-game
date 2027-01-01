@tool
class_name EmpowermentDefinition
extends StatusDefinition

enum Scope { SKILLS, BASIC_ATTACKS, ANY }
@export var empowered_visual: SkillVisual
@export var scope := Scope.SKILLS
@export var uses := 1
@export var any_tags: Array[StringName] = []
@export var required_tags: Array[StringName] = []
@export var excluded_tags: Array[StringName] = []
@export var bonuses: Array[EmpowermentModifier] = []

func _init() -> void:
	category = Category.EMPOWERMENT
	stacking = Stacking.REFRESH
	prominent = true

func matches(tags: Array[StringName], basic: bool) -> bool:
	return (scope == Scope.ANY or (scope == Scope.BASIC_ATTACKS) == basic) and GameplayTag.matches(tags, required_tags, excluded_tags,any_tags)

func scalable_values() -> Array[Binding]:
	var values := super.scalable_values()
	for bonus in bonuses:
		if bonus and bonus.percent_parameter:
			values.append(Binding.new(bonus.percent_parameter,Binding.Unit.PERCENT,Binding.Role.SPELL_BONUS))
	return values

func validate() -> PackedStringArray:
	var errors := super.validate()
	if empowered_visual: errors.append_array(empowered_visual.validate())
	if id.is_empty() or title.is_empty() or scope not in Scope.values() or uses < 1 or bonuses.is_empty() or category != Category.EMPOWERMENT or stacking != Stacking.REFRESH:
		errors.append("Invalid empowerment definition")
	if not GameplayTag.valid(required_tags,excluded_tags,any_tags): errors.append("Conflicting empowerment tags")
	for bonus in bonuses:
		if not bonus or not bonus.valid(): errors.append("Invalid empowerment modifier")
	return errors
