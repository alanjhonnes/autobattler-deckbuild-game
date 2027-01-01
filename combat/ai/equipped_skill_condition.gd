@tool
class_name EquippedSkillCondition
extends AICondition

@export var require_usable := false
@export var any_tags: Array[StringName] = []
@export var required_tags: Array[StringName] = []
@export var excluded_tags: Array[StringName] = []

func matches(actor: CombatantState, _target: CombatantState, _state: BattleState) -> bool:
	for slot in actor.loadout.slots:
		if slot.binding_id != &"basic" and GameplayTag.matches(slot.tags(),required_tags,excluded_tags,any_tags):
			return true
	return false

func matches_slot(actor: CombatantState, target: CombatantState, state: BattleState, setup: SkillSlotState) -> bool:
	if not require_usable or not setup: return matches(actor,target,state)
	var rules := actor.definition.priorities
	var grant: EmpowermentDefinition
	for effect in setup.definition.effects:
		if effect is GrantEmpowermentEffect: grant = effect.status
	for i in mini(rules.size(),actor.loadout.slots.size()):
		var slot := actor.loadout.slots[i]
		var rule := rules[i]
		if not rule or rule.manual_only or slot == setup or not slot.is_ready() or slot.binding_id == &"basic": continue
		if not GameplayTag.matches(slot.tags(),required_tags,excluded_tags,any_tags): continue
		if grant and not grant.matches(slot.tags(),false): continue
		var cost := ActionRules.preview(actor,setup)
		if not cost.allowed(): return false
		for unit in state.units:
			if unit.health <= 0 or slot.definition.targeting.rejection(actor,unit,slot.definition.targets_ally): continue
			# Evaluate ordinary target conditions without recursively planning more setups.
			if not rule.matches(actor,unit,state): continue
			var spell := ActionRules.check(actor,slot,unit,false,grant)
			if not spell.allowed(): continue
			if not _in_time(rule,unit,state,spell.duration): continue
			if actor.unlimited_resources or (actor.energy >= cost.energy + spell.energy and actor.adrenaline >= cost.adrenaline + spell.adrenaline):
				return true
	return false

func _in_time(rule: SkillRule, unit: CombatantState, state: BattleState, duration: float) -> bool:
	# The AI can start the follow-up no earlier than the next tick.
	for condition in rule.conditions:
		if condition is CastingCondition and not condition.can_interrupt(unit,state,duration,1): return false
	return true

func validate() -> PackedStringArray:
	if (required_tags.is_empty() and any_tags.is_empty()) or not GameplayTag.valid(required_tags,excluded_tags,any_tags):
		return PackedStringArray(["Missing or conflicting equipped skill tags"])
	return PackedStringArray()

func describe() -> String:
	var tags := " + ".join(required_tags)
	if any_tags: tags += " any of " + ", ".join(any_tags)
	if excluded_tags: tags += " excluding " + ", ".join(excluded_tags)
	return ("Requires a ready automatic skill with " if require_usable else "Requires an equipped skill with ") + tags
