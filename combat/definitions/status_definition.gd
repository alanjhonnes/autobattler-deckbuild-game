class_name StatusDefinition
extends Resource

const Modifier = preload("res://combat/definitions/stat_modifier.gd")
@export var stat_modifiers: Array[Modifier] = []

enum Category { TAG, BUFF, AILMENT, CURSE, STANCE, EMPOWERMENT }
enum Stacking { UNIQUE, REFRESH, INDEPENDENT }
@export var visual: SkillVisual
@export var id: StringName
@export var title: String
## Tooltip text may use {potency} and {duration} from the active effect.
@export_multiline var description: String
@export var category := Category.TAG
@export var stacking := Stacking.UNIQUE
## Optional gameplay limit per recipient for independently timed stacks.
## Zero leaves only the simulation safety limits.
@export_range(0,512) var max_stacks := 0
@export var duration := 0.0
@export var priority := 0
@export var show_synergies := false
@export var prominent := false
@export var tint := Color("b0dbff")
## Shared symbol for effects that should look the same across different skills.
@export var icon: StringName
enum Application { STATUS, PROTECT, STACK }
@export var application := Application.STATUS

func application_kind() -> StringName:
	match application:
		Application.PROTECT: return BattleEvent.PROTECT
		Application.STACK: return BattleEvent.APPLY_STACK
	return BattleEvent.STATUS

enum Amount { NONE, POTENCY, STACK_COUNT }
@export var amount_mode := Amount.NONE
@export var report_expiry := false
@export var stuns := false
@export var reactions: Array[TriggeredReaction] = []
## Set on prepared copies only. Persistent triggers keep the original caster ranks.
var trigger_ranks := {}
@export var behaviors: Array[StatusBehavior] = []
@export var modifiers: Dictionary[CombatStat.Type, float] = {}

func modifier_summary(stacks := 1) -> String:
	var parts := PackedStringArray()
	var product := multiplier_summary(stacks)
	if product: parts.append(product)
	for stat in modifiers:
		var value: float = modifiers[stat] * stacks
		var label := String(CombatStat.Type.keys()[stat]).replace("_"," ").to_lower()
		match stat:
			CombatStat.Type.BLOCK_CHANCE: parts.append("%d%% chance to block a direct hit and its on-hit effects" % roundi(value*100))
			CombatStat.Type.ATTACK_SPEED, CombatStat.Type.CAST_SPEED, CombatStat.Type.WEAPON_DAMAGE, CombatStat.Type.RECHARGE_RATE:
				if stat == CombatStat.Type.RECHARGE_RATE: label = "cooldown recharge rate"
				parts.append("%+d%% %s" % [roundi(value*100),label])
			_: parts.append("%+d %s" % [value,label])
	return ", ".join(parts)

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
	if visual: errors.append_array(visual.validate())
	if application not in Application.values() or amount_mode not in Amount.values(): errors.append("Invalid status application")
	if category == Category.EMPOWERMENT and not self is EmpowermentDefinition: errors.append("Expected empowerment definition")
	if max_stacks < 0 or max_stacks > CombatantState.MAX_INDEPENDENT_STACKS or (max_stacks and stacking != Stacking.INDEPENDENT):
		errors.append("Invalid independent stack limit")
	if category == Category.STANCE and (duration <= 0 or stacking != Stacking.REFRESH):
		errors.append("Stances require a positive duration and refresh stacking")
	if category < 0 or category >= Category.size(): errors.append("unknown status category")
	if stacking < 0 or stacking >= Stacking.size(): errors.append("unknown stacking policy")
	if not is_finite(duration) or duration < 0: errors.append("invalid status duration")
	if stuns and duration <= 0: errors.append("Stun needs a positive duration")
	var keys := {}
	for rule in reactions:
		if not rule or keys.has(rule.key):
			errors.append("Missing or duplicate status trigger")
			continue
		keys[rule.key] = true
		errors.append_array(rule.validate())
	for behavior in behaviors:
		if not behavior: errors.append("null status behavior")
		else: errors.append_array(behavior.validate())
	for value in modifiers.values():
		if not is_finite(value): errors.append("invalid stat modifier")
	return errors
