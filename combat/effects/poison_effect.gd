class_name PoisonEffect
extends SkillEffect

@export_range(1, 100) var damage_per_second := 3
@export_range(1, 60) var seconds := 5


func resolve(context: EffectContext) -> void:
	context.poison(damage_per_second, seconds)


func relationships() -> Dictionary:
	return {&"produces": &"Poison"}
