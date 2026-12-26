class_name DamageEffect
extends SkillEffect

## Positive percentages replace fixed damage. Round only after applying weapon damage.
@export var weapon_percent := 0.0
@export var bonus_percent := 0.0
@export var amount := 10
@export var bonus_status: StatusDefinition
@export var bonus := 0
@export var consume := false
@export var amount_scaling: AttributeScaling
@export var bonus_scaling: AttributeScaling


# A debuff can reduce a weapon coefficient to zero. Keep the damage source.
var _weapon_mode := false

func uses_weapon() -> bool:
	return _weapon_mode or weapon_percent > 0

func _set_weapon_percent(value: float) -> void:
	_weapon_mode = true
	weapon_percent = value

func relationships() -> Dictionary:
	if bonus_status == null:
		return {}
	return {&"consumes": bonus_status.id} if consume else {&"exploits": bonus_status.id}


func resolve(context: EffectContext) -> void:
	var enhanced: bool = bonus_status != null and context.has_status(bonus_status.id)
	var removed: StringName = bonus_status.id if enhanced and consume else &""
	var attack := context.attack_value()
	context.hit(damage_for(attack), bonus_for(attack) if enhanced else 0, removed)


func damage_for(attack: float) -> int:
	return roundi(attack * weapon_percent / 100.0) if uses_weapon() else amount


func bonus_for(attack: float) -> int:
	return roundi(attack * bonus_percent / 100.0) if uses_weapon() else bonus


func scalable_values() -> Array[Value]:
	if uses_weapon():
		return [Value.new(weapon_percent, amount_scaling, _set_weapon_percent, Value.Unit.WEAPON_PERCENT),
			Value.new(bonus_percent, bonus_scaling, func(v: float): bonus_percent = v, Value.Unit.WEAPON_PERCENT)]
	return [Value.new(amount, amount_scaling, func(v: float): amount = roundi(v)),
		Value.new(bonus, bonus_scaling, func(v: float): bonus = roundi(v))]

func validate() -> PackedStringArray:
	var errors := super.validate()
	for percent in [weapon_percent, bonus_percent]:
		if not is_finite(percent) or percent < 0: errors.append("invalid weapon damage percentage")
	if amount < 0 or bonus < 0: errors.append("invalid damage parameter")
	return errors


func scale_enemy(multiplier: float) -> void:
	if not uses_weapon(): amount = roundi(amount * multiplier)


func describe() -> String:
	if uses_weapon():
		return str(weapon_percent) + "% weapon damage" + (" +" + str(bonus_percent) + "% bonus" if bonus_percent else "")
	return "%d damage" % amount + (" +%d bonus" % bonus if bonus else "")


func describe_for(attack: float) -> String:
	if not uses_weapon(): return describe()
	var extra := " +%d" % bonus_for(attack) if bonus_percent > 0 else ""
	return describe() + " (%d damage%s)" % [damage_for(attack), extra]


func parameters() -> Dictionary:
	if uses_weapon():
		return {Parameter.WEAPON_PERCENT: weapon_percent, Parameter.BONUS_PERCENT: bonus_percent}
	return {Parameter.AMOUNT: amount, Parameter.BONUS: bonus}


func referenced_statuses() -> Array[StatusDefinition]:
	return [bonus_status] if bonus_status else []
