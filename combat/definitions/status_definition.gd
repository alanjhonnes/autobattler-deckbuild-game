class_name StatusDefinition
extends Resource

const Modifier = preload("res://combat/definitions/stat_modifier.gd")
@export var stat_modifiers: Array[Modifier] = []

enum Category { TAG, BUFF, AILMENT, CURSE, STANCE }
enum Stacking { UNIQUE, REFRESH, INDEPENDENT }
@export var id: StringName
@export var title: String
## Tooltip text may use {potency} and {duration} from the active effect.
@export_multiline var description: String
@export var category := Category.TAG
@export var stacking := Stacking.UNIQUE
@export var duration := 0.0
@export var priority := 0
@export var prominent := false
@export var tint := Color("b0dbff")
## Shared symbol for effects that should look the same across different skills.
@export var icon: StringName
@export var apply_event: StringName = BattleEvent.STATUS
enum Amount { NONE, POTENCY, STACK_COUNT }
@export var amount_mode := Amount.NONE
@export var report_expiry := false
@export var behaviors: Array[StatusBehavior] = []
@export var modifiers: Dictionary[CombatStat.Type, float] = {}

func multiplier_summary(stacks: int) -> String:
	var parts := PackedStringArray()
	for modifier in stat_modifiers:
		if modifier.operation != Modifier.Operation.MULTIPLY:
			continue
		var label := String(CombatStat.Type.keys()[modifier.stat]).replace("_"," ").to_lower()
		var change := (pow(modifier.value,stacks)-1.0)*100.0
		parts.append("%s%s%% %s" % ["+" if change > 0 else "",String.num(change,2).trim_suffix(".0"),label])
	return ", ".join(parts)


static func flag(identity: StringName) -> StatusDefinition:
	var data := StatusDefinition.new()
	data.id = identity
	data.title = String(identity)
	return data

func validate() -> PackedStringArray:
	var errors := Modifier.validate_all(stat_modifiers)
	if category == Category.STANCE and (duration <= 0 or stacking != Stacking.REFRESH):
		errors.append("Stances require a positive duration and refresh stacking")
	if category < 0 or category >= Category.size(): errors.append("unknown status category")
	if stacking < 0 or stacking >= Stacking.size(): errors.append("unknown stacking policy")
	if not is_finite(duration) or duration < 0: errors.append("invalid status duration")
	for behavior in behaviors:
		if not behavior: errors.append("null status behavior")
		else: errors.append_array(behavior.validate())
	for value in modifiers.values():
		if not is_finite(value): errors.append("invalid stat modifier")
	return errors
