class_name DamageEffect
extends SkillEffect

@export var use_attack := false
@export var amount := 10
@export var bonus_status: StatusDefinition
@export var bonus := 0
@export var consume := false
@export var amount_scaling: AttributeScaling
@export var bonus_scaling: AttributeScaling


func relationships() -> Dictionary:
	if bonus_status == null:
		return {}
	return {&"consumes": bonus_status.id} if consume else {&"exploits": bonus_status.id}


func resolve(context: EffectContext) -> void:
	var enhanced: bool = bonus_status != null and context.has_status(bonus_status.id)
	var removed: StringName = bonus_status.id if enhanced and consume else &""
	context.hit(context.attack_value() if use_attack else amount, bonus if enhanced else 0, removed)


func tune(ranks: Dictionary) -> void:
	if amount_scaling: amount = amount_scaling.apply(amount, ranks)
	if bonus_scaling: bonus = bonus_scaling.apply(bonus, ranks)


func scaling_description() -> PackedStringArray:
	var parts := PackedStringArray()
	if amount_scaling: parts.append(amount_scaling.describe(amount))
	if bonus_scaling: parts.append(bonus_scaling.describe(bonus))
	return parts


func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if amount < 0 or bonus < 0: errors.append("invalid damage parameter")
	if amount_scaling and not amount_scaling.valid(): errors.append("invalid amount scaling")
	if bonus_scaling and not bonus_scaling.valid(): errors.append("invalid bonus scaling")
	return errors


@export var level_gain := 0
func scale_level(levels: int) -> void:
	amount += level_gain * levels

func scale_enemy(multiplier: float) -> void:
	if not use_attack: amount = roundi(amount * multiplier)


func describe() -> String:
	return "%d damage" % amount + (" +%d bonus" % bonus if bonus else "")


func parameters() -> Dictionary:
	return {Parameter.AMOUNT: amount, Parameter.BONUS: bonus}


func referenced_statuses() -> Array[StatusDefinition]:
	return [bonus_status] if bonus_status else []


func scaling_rules() -> Array[AttributeScaling]:
	var result: Array[AttributeScaling] = []
	if amount_scaling: result.append(amount_scaling)
	if bonus_scaling: result.append(bonus_scaling)
	return result
