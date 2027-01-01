@tool
class_name StatusDefinition
extends Resource

const Modifier = preload("res://combat/definitions/stat_modifier.gd")
@export var stat_modifiers: Array[Modifier] = []

enum Category { TAG, BUFF, AILMENT, CURSE, STANCE, EMPOWERMENT }
# Append only. Existing .tres files store these as numbers.
enum Stacking { UNIQUE, REFRESH, INDEPENDENT, REPLACE_WEAKER, EXTEND_DURATION, ADD_POTENCY }
enum AtLimit { REJECT, REFRESH_OLDEST }
const MAX_MERGED_VALUE := 2147483647
## Optional mutually exclusive family. Weapon effects also infer one from carried types.
@export var exclusive_group: StringName
@export var attack_condition: CombatCondition
@export var attack_bonus_parameter: ScalableParameter
@export var attack_bonus := 0.0:
	get: return attack_bonus_parameter.base / 100.0 if attack_bonus_parameter else attack_bonus
@export var visual: SkillVisual
@export var id: StringName
@export var title: String
## Tooltip text may use {potency} and {duration} from the active effect.
@export_multiline var description_template: String
@export var description_values: Array[ScalableParameter] = []
@export_multiline var description: String:
	get:
		if description_values.is_empty(): return description
		var text := description_template
		for i in description_values.size():
			if not description_values[i]: continue
			text = text.replace("{%d}" % i,String.num(description_values[i].base,2).trim_suffix(".0"))
		return text
@export var category := Category.TAG
@export var stacking := Stacking.UNIQUE
## Optional gameplay limit per recipient for independently timed stacks.
## Zero leaves only the simulation safety limits.
@export_range(0,512) var max_stacks := 0
@export var at_limit := AtLimit.REJECT
## Merge policies only. Zero leaves just the numeric safety limit.
@export var max_potency := 0
@export var max_duration := 0.0
@export_range(0, 100000) var damage_per_second := 0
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
@export var block_from_potency := false
@export var modifiers: Dictionary[CombatStat.Type, float] = {}

func merges() -> bool:
	return stacking == Stacking.ADD_POTENCY or stacking == Stacking.EXTEND_DURATION

func requires_timer() -> bool:
	return duration > 0 or max_duration > 0 or stuns or category == Category.STANCE or stacking == Stacking.EXTEND_DURATION

func potency_limit() -> int:
	return max_potency if max_potency else MAX_MERGED_VALUE

func duration_limit() -> int:
	return BattleState.ticks(max_duration) if max_duration else MAX_MERGED_VALUE

func stacking_text() -> String:
	var parts := PackedStringArray()
	match stacking:
		Stacking.REPLACE_WEAKER: parts.append("Higher potency wins. Ties keep the longer duration.")
		Stacking.EXTEND_DURATION: parts.append("Adds duration. Keeps potency and the original caster.")
		Stacking.ADD_POTENCY: parts.append("Adds potency. Keeps the longer duration and the original caster.")
		Stacking.INDEPENDENT:
			if max_stacks: parts.append("Up to %d stacks." % max_stacks)
			if at_limit == AtLimit.REFRESH_OLDEST: parts.append("At the limit, refreshes the oldest stack with the new application.")
	if max_potency: parts.append("Maximum potency %d." % max_potency)
	if max_duration: parts.append("Maximum duration %ss." % max_duration)
	return " ".join(parts)

func modifier_summary(stacks := 1, include_overrides := true) -> String:
	var parts := PackedStringArray()
	var product := multiplier_summary(stacks,include_overrides)
	if product: parts.append(product)
	for stat in modifiers:
		var value: float = modifiers[stat] * stacks
		var label := String(CombatStat.Type.keys()[stat]).replace("_"," ").to_lower()
		match stat:
			CombatStat.Type.ATTACK_BLOCK_CHANCE: parts.append("%d%% chance to block weapon attacks" % roundi(value*100))
			CombatStat.Type.BLOCK_CHANCE: parts.append("%d%% chance to block a direct hit and its on-hit effects" % roundi(value*100))
			CombatStat.Type.ATTACK_SPEED, CombatStat.Type.CAST_SPEED, CombatStat.Type.WEAPON_DAMAGE, CombatStat.Type.RECHARGE_RATE:
				if stat == CombatStat.Type.RECHARGE_RATE: label = "cooldown recharge rate"
				parts.append("%+d%% %s" % [roundi(value*100),label])
			_: parts.append("%+d %s" % [value,label])
	return ", ".join(parts)

func multiplier_summary(stacks: int, include_overrides := true) -> String:
	var parts := PackedStringArray()
	for modifier in stat_modifiers:
		if modifier.operation == Modifier.Operation.OVERRIDE:
			if include_overrides:
				var stat := String(CombatStat.Type.keys()[modifier.stat]).replace("_"," ").to_lower()
				var amount := str(modifier.value).trim_suffix(".0")
				if modifier.stat in [CombatStat.Type.BLOCK_CHANCE,CombatStat.Type.ATTACK_BLOCK_CHANCE,CombatStat.Type.HIT_CHANCE]:
					amount = str(modifier.value * 100).trim_suffix(".0") + "%"
				parts.append("Override %s to %s (priority %d)" % [stat,amount,modifier.priority])
			continue
		if modifier.operation == Modifier.Operation.FLAT:
			parts.append("%+d %s" % [modifier.value * stacks,String(CombatStat.Type.keys()[modifier.stat]).to_lower()])
			continue
		if modifier.operation == Modifier.Operation.INCREASED:
			var name := String(CombatStat.Type.keys()[modifier.stat]).replace("_"," ").to_lower()
			parts.append("%+d%% %s" % [roundi(modifier.value * stacks * 100),name])
			continue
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

func group_for(types: Array) -> StringName:
	if category == Category.STANCE: return &"stance"
	if exclusive_group: return exclusive_group
	if &"imbuement" in types: return &"imbuement"
	if &"enhancement" in types: return &"enhancement"
	return &""

const Binding = preload("res://combat/definitions/scalable_value.gd")

func scalable_values() -> Array[Binding]:
	var values: Array[Binding] = []
	if attack_bonus_parameter:
		values.append(Binding.new(attack_bonus_parameter,Binding.Unit.PERCENT,Binding.Role.ATTACK_BONUS))
	for entry in stat_modifiers:
		if entry and entry.value_parameter:
			var role := Binding.Role.ARMOR if entry.stat == CombatStat.Type.ARMOR else Binding.Role.POTENCY
			values.append(Binding.new(entry.value_parameter,Binding.Unit.COUNT,role))
	return values

func validate() -> PackedStringArray:
	var errors := Modifier.validate_all(stat_modifiers)
	var bindings := scalable_values()
	if bindings: errors.append_array(Binding.errors(bindings))
	if description_values.has(null): errors.append("Missing description parameter")
	for binding in bindings:
		if not binding.parameter.formula: continue
		if binding.parameter != attack_bonus_parameter or not attack_condition or not binding.parameter.formula.valid(false):
			errors.append("Only conditional Attack bonuses support hit formulas")
	if exclusive_group == &"stance" or (exclusive_group and stacking == Stacking.INDEPENDENT):
		errors.append("Invalid exclusive status group")
	if not is_finite(attack_bonus) or attack_bonus < -1 or (attack_condition and not attack_condition.valid()):
		errors.append("Invalid conditional Attack bonus")
	if visual: errors.append_array(visual.validate())
	if application not in Application.values() or amount_mode not in Amount.values(): errors.append("Invalid status application")
	if category == Category.EMPOWERMENT and not self is EmpowermentDefinition: errors.append("Expected empowerment definition")
	if max_stacks < 0 or max_stacks > CombatantState.MAX_INDEPENDENT_STACKS or (max_stacks and stacking != Stacking.INDEPENDENT):
		errors.append("Invalid independent stack limit")
	if at_limit not in AtLimit.values() or (at_limit == AtLimit.REFRESH_OLDEST and (stacking != Stacking.INDEPENDENT or max_stacks <= 0)):
		errors.append("Refresh oldest needs a positive independent stack limit")
	if max_potency < 0 or max_potency > MAX_MERGED_VALUE or not is_finite(max_duration) or max_duration < 0 or max_duration > float(MAX_MERGED_VALUE)/BattleState.HZ:
		errors.append("Invalid merge limit")
	if not merges() and (max_potency or max_duration): errors.append("Merge limits require a merge policy")
	if stacking == Stacking.EXTEND_DURATION and duration <= 0: errors.append("Extending requires a timed status")
	if category == Category.EMPOWERMENT and stacking != Stacking.REFRESH: errors.append("Empowerments require refresh stacking")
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
