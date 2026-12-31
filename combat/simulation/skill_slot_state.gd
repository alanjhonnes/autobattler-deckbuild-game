class_name SkillSlotState
extends RefCounted

var definition: SkillDefinition
var remaining := 0
var cooldown_ticks := 0
var _fraction := 0.0
## Saved cooldowns use ticks, including any partial tick earned by faster recharge.
var work_remaining: float:
	get: return remaining - _fraction
	set(value):
		cooldown_ticks = 0
		remaining = ceili(value)
		_fraction = remaining - value

var resolving := false
var binding_id: StringName


func _init(skill: SkillDefinition) -> void:
	definition = skill


var _tags: Array[StringName] = []

func tags() -> Array[StringName]:
	if _tags.is_empty(): _tags = definition.gameplay_tags(binding_id == &"basic")
	return _tags

func valid_saved_timer(ticks: Variant) -> bool:
	return valid_timer(ticks,definition)

# Saves contain remaining work, not the ranks or caster values at action end.
static func valid_timer(ticks: Variant, skill: SkillDefinition) -> bool:
	if typeof(ticks) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(ticks) or ticks < 0 or ticks > 9007199254740991:
		return false
	var param := skill.cooldown_parameter
	if param.formula:
		return param.formula.maximum < 0 or ticks <= BattleState.ticks(param.formula.maximum)
	return param.scaling != null or ticks <= BattleState.ticks(param.base)

static func valid_bindings(timers: Variant, unit: CombatantState) -> bool:
	if not timers is Dictionary: return false
	var slots := unit.loadout.slots
	if timers.size() != slots.size(): return false
	for slot in slots:
		if not slot.valid_saved_timer(timers.get(slot.binding_id)): return false
	return true

func start_cooldown(seconds := definition.cooldown) -> void:
	_fraction = 0.0
	remaining = BattleState.ticks(seconds)
	cooldown_ticks = remaining


func recharge_progress(unit: CombatantState) -> float:
	if not remaining:
		return 1.0
	# Older saves only carry remaining work. Estimate the original duration once.
	if not cooldown_ticks:
		cooldown_ticks = maxi(remaining,BattleState.ticks(definition.cooldown_parameter.for_caster(unit)))
	return clampf(1.0-work_remaining/cooldown_ticks,0.0,1.0)


func advance_cooldown(ticks: float) -> void:
	if remaining == 0: return
	_fraction += maxf(0.0, ticks)
	var whole := floori(_fraction)
	remaining = maxi(0, remaining - whole)
	_fraction = _fraction - whole if remaining else 0.0


func is_ready() -> bool:
	return remaining == 0 and not resolving
