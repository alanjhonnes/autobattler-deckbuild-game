@tool
class_name DamageEffect
extends SkillEffect

var amount_formula: EffectFormula:
	get: return amount_parameter.formula
	set(value): amount_parameter.formula = value

func formula() -> EffectFormula:
	return amount_formula

@export var weapon_mode := false
var weapon_percent: float:
	get: return amount_parameter.base if weapon_mode else 0.0
	set(value):
		weapon_mode = value != 0
		if weapon_mode: amount_parameter.base = value
var bonus_percent: float:
	get: return bonus_parameter.base if weapon_mode else 0.0
	set(value): bonus_parameter.base = value
@export var amount_parameter := ScalableParameter.new(10)
var amount: int:
	get: return roundi(amount_parameter.base)
	set(value): amount_parameter.base = value
@export var bonus_status: StatusDefinition
@export var bonus_parameter := ScalableParameter.new(0)
var bonus: int:
	get: return roundi(bonus_parameter.base)
	set(value): bonus_parameter.base = value
@export var consume := false


func uses_weapon() -> bool:
	return weapon_mode

func links() -> Array[Relationship]:
	if not bonus_status: return []
	return [Relationship.new(Relation.CONSUMES if consume else Relation.EXPLOITS,bonus_status)]

func gameplay_tags() -> Array[StringName]:
	return [GameplayTag.DAMAGE]

func resolve(context: EffectContext) -> void:
	context.after_hit(resolve_hit(context))

func produces_hit() -> bool:
	return true

func resolve_hit(context: EffectContext) -> HitResult:
	var enhanced: bool = bonus_status != null and context.has_status(bonus_status.id)
	var removed: StringName = bonus_status.id if enhanced and consume else &""
	var attack := context.attack_value()
	var precise := context.modifies_damage() or amount_formula != null
	var base := amount_parameter.evaluate(context,_base(attack,precise))
	return context.hit(base, _bonus(attack,precise) if enhanced else 0.0, removed, amount_formula != null)


# The existing roster rounds weapon base and bonus separately. When modifying
# damage use the unrounded coefficients until the final output calculation.
func _base(attack: float, precise: bool) -> float:
	if not uses_weapon(): return amount_parameter.base if amount_formula else amount
	return attack * weapon_percent / 100.0 if precise else damage_for(attack)

func _bonus(attack: float, precise: bool) -> float:
	return attack * bonus_percent / 100.0 if precise and uses_weapon() else bonus_for(attack)

func damage_for(attack: float) -> int:
	return roundi(attack * weapon_percent / 100.0) if uses_weapon() else amount


func bonus_for(attack: float) -> int:
	return roundi(attack * bonus_percent / 100.0) if uses_weapon() else bonus


func scalable_values() -> Array[Value]:
	var unit := Value.Unit.WEAPON_PERCENT if uses_weapon() else Value.Unit.COUNT
	return [Value.new(amount_parameter,unit,Value.Role.DAMAGE),
		Value.new(bonus_parameter,unit,Value.Role.BONUS)]

func validate() -> PackedStringArray:
	var errors := super.validate()
	for percent in [weapon_percent, bonus_percent]:
		if not is_finite(percent) or percent < 0: errors.append("invalid weapon damage percentage")
	if bonus_parameter.formula: errors.append("Conditional bonus does not support formulas")
	if amount < 0 or bonus < 0: errors.append("invalid damage parameter")
	return errors


func scale_enemy(multiplier: float) -> void:
	if not uses_weapon(): amount = roundi(amount * multiplier)


func describe() -> String:
	if uses_weapon():
		return str(weapon_percent) + "% weapon damage" + formula_text() + (" +" + str(bonus_percent) + "% bonus" if bonus_percent else "")
	return "%d damage" % amount + formula_text() + (" +%d bonus" % bonus if bonus else "")


func describe_for(attack: float) -> String:
	if amount_formula or not uses_weapon(): return describe()
	var extra := " +%d" % bonus_for(attack) if bonus_percent > 0 else ""
	return describe() + " (%d damage%s)" % [damage_for(attack), extra]


func preview_text(attack: float, modifiers: ActionExecutionModifiers) -> String:
	if amount_formula: return describe()
	var precise := modifiers.affects(EmpowermentModifier.Stat.DAMAGE)
	var raw := _base(attack,precise)
	var base := modifiers.magnitude(EmpowermentModifier.Stat.DAMAGE,raw)
	var enhanced := modifiers.magnitude(EmpowermentModifier.Stat.DAMAGE,raw + _bonus(attack,precise))
	return "%d damage" % base + (" +%d bonus" % (enhanced-base) if bonus_status else "")

func parameters() -> Dictionary:
	if uses_weapon():
		return {Parameter.WEAPON_PERCENT: weapon_percent, Parameter.BONUS_PERCENT: bonus_percent}
	return {Parameter.AMOUNT: amount, Parameter.BONUS: bonus}


func referenced_statuses() -> Array[StatusDefinition]:
	if bonus_status: return [bonus_status]
	return []
