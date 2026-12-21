class_name DamageEffect
extends SkillEffect

@export var use_attack := false
@export var amount := 10
@export var bonus_status: StringName
@export var bonus := 0
@export var consume := false


func relationships() -> Dictionary:
	if bonus_status.is_empty():
		return {}
	return {&"consumes": bonus_status} if consume else {&"exploits": bonus_status}


func resolve(context: EffectContext) -> void:
	var enhanced := not bonus_status.is_empty() and context.has_status(bonus_status)
	var removed := bonus_status if enhanced and consume else &""
	context.hit(context.attack_value() if use_attack else amount, bonus if enhanced else 0, removed)
