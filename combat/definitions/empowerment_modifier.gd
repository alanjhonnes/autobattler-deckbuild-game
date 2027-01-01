@tool
class_name EmpowermentModifier
extends Resource

enum Stat { DAMAGE, HEALING, POTENCY, ENERGY, ADRENALINE, SPEED, OUTPUT, PENETRATION, ENERGY_REFUND, CURSE_DURATION }
const Modifier = preload("res://combat/definitions/stat_modifier.gd")
@export var stat := Stat.DAMAGE
@export var operation := Modifier.Operation.INCREASED
@export var percent_parameter: ScalableParameter
@export var value := 0.0:
	get: return percent_parameter.base / 100.0 if percent_parameter else value

func valid() -> bool:
	if stat == Stat.ENERGY_REFUND:
		return operation == Modifier.Operation.FLAT and value > 0 and value <= 1
	return stat in Stat.values() and operation in [Modifier.Operation.FLAT, Modifier.Operation.INCREASED, Modifier.Operation.MULTIPLY] and is_finite(value) and (operation != Modifier.Operation.MULTIPLY or value >= 0)

func describe() -> String:
	if stat == Stat.ENERGY_REFUND: return "Recover %s%% of energy spent on completion" % String.num(value * 100,2)
	var label := String(Stat.keys()[stat]).capitalize()
	match operation:
		Modifier.Operation.INCREASED: return "%+.1f%% %s" % [100 * value,label]
		Modifier.Operation.MULTIPLY: return "×%s %s" % [value,label]
	return "%+.2f %s" % [value,label]
