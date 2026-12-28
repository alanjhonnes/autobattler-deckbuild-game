class_name EmpowermentModifier
extends Resource

enum Stat { DAMAGE, HEALING, POTENCY, ENERGY, ADRENALINE, SPEED, OUTPUT, PENETRATION }
const Modifier = preload("res://combat/definitions/stat_modifier.gd")
@export var stat := Stat.DAMAGE
@export var operation := Modifier.Operation.INCREASED
@export var value := 0.0

func valid() -> bool:
	return stat in Stat.values() and operation in [Modifier.Operation.FLAT, Modifier.Operation.INCREASED, Modifier.Operation.MULTIPLY] and is_finite(value) and (operation != Modifier.Operation.MULTIPLY or value >= 0)

func describe() -> String:
	var label := String(Stat.keys()[stat]).capitalize()
	match operation:
		Modifier.Operation.INCREASED: return "%+.1f%% %s" % [100 * value,label]
		Modifier.Operation.MULTIPLY: return "×%s %s" % [value,label]
	return "%+.2f %s" % [value,label]
