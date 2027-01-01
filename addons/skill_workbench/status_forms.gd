@tool
extends RefCounted

# These are views of one document, never extra resource slots. Keep the root
# for identity and text so description diagnostics stay next to the preview.
const SECTIONS := {
	"": ["id","title","category","duration","description","description_template","description_values"],
	"Stacking": ["stacking","max_stacks","at_limit","max_potency","max_duration","exclusive_group","priority"],
	"Behaviors": ["stuns","block_from_potency","damage_per_second","behaviors"],
	"Stat modifiers": ["stat_modifiers","modifiers"],
	"Attack bonus": ["attack_condition","attack_bonus","attack_bonus_parameter"],
	"Empowerment": ["scope","uses","required_tags","any_tags","excluded_tags","bonuses"],
	"Presentation": ["icon","tint","prominent","show_synergies","visual","empowered_visual","application","amount_mode","report_expiry"],
}
const REACTION := {
	"Event": ["key","trigger","side","health_threshold","crossing_up","self_end_only","ailment_source"],
	"Payload roles": ["source","recipient"],
	"Requirements": ["conditions","status","tag_subject","required_tags","any_tags","excluded_tags","condition"],
	"Frequency": ["scope","every","cooldown","activation_limit","once_per_action","preserve_on_refresh"],
}
const Regeneration = preload("res://combat/effects/regeneration_behavior.gd")
const Hook = CombatReaction.Hook
const Filter = TriggeredReaction.Condition
const Policy = StatusDefinition.Stacking
const Modifier = StatusDefinition.Modifier

static func section_for(field: String) -> String:
	for section in SECTIONS:
		if field in SECTIONS[section]: return section
	return ""

static func sections(status: StatusDefinition) -> Array:
	var result := SECTIONS.keys()
	result.erase("")
	if not status is EmpowermentDefinition: result.erase("Empowerment")
	return result

static func caption(status: StatusDefinition, section: String) -> String:
	match section:
		"Stacking": return "Stacking   •   " + str(Policy.find_key(status.stacking)).capitalize()
		"Behaviors": return "Behaviors   •   %d" % status.behaviors.size()
		"Stat modifiers": return "Stat modifiers   •   %d" % (status.stat_modifiers.size()+status.modifiers.size())
		"Empowerment": return "Empowerment   •   %d bonuses" % status.bonuses.size()
	return section

static func guidance(status: StatusDefinition, section: String) -> String:
	match section:
		"": return "Edit the default definition here. An applying effect can override duration and supply potency."
		"Stacking":
			if status is EmpowermentDefinition: return "Empowerments require Refresh stacking."
			if status.category == StatusDefinition.Category.STANCE: return "Stances require Refresh and a positive duration. They share the stance group."
			return "Switching policy keeps your settings. Clear incompatible limits before saving."
		"Behaviors": return "Periodic damage and mitigation use applied potency. Regeneration spreads potency over the default duration."
		"Stat modifiers": return "Stat modifiers and flat adjustments both apply. Increased uses fractions (0.2 adds 20%). Multiply uses factors (1.2 multiplies by 120%)."
		"Attack bonus": return "A condition is required for this bonus to apply. Only direct Attack skills qualify. Basic attacks are excluded."
		"Empowerment": return "Scope and tag filters select qualifying actions. Bonuses apply to those actions while uses remain."
		"Presentation": return "Choose the status display, visual profiles and combat events. Open Visuals to edit the profiles."
	return ""

static func visible_field(node: Resource, field: StringName) -> bool:
	if node is StatusDefinition:
		match field:
			&"max_stacks": return node.stacking == Policy.INDEPENDENT or node.max_stacks != 0
			&"at_limit": return (node.stacking == Policy.INDEPENDENT and node.max_stacks > 0) or node.at_limit != StatusDefinition.AtLimit.REJECT
			&"max_duration", &"max_potency": return node.merges() or node.get(field) != 0
			&"exclusive_group": return node.stacking != Policy.INDEPENDENT and node.category != StatusDefinition.Category.STANCE or node.exclusive_group != &""
			&"description": return node.description_values.is_empty()
	if node is Modifier and field == &"priority": return node.operation == Modifier.Operation.OVERRIDE
	if node is TriggeredReaction:
		match field:
			&"health_threshold","crossing_up": return node.trigger == Hook.HEALTH_CROSSING
			&"self_end_only": return node.trigger == Hook.STATUS_ENDED or node.self_end_only
			&"ailment_source": return node.trigger == Hook.STATUS_APPLIED or node.ailment_source != TriggeredReaction.AilmentSource.UNFILTERED
			&"status": return node.status != null or node.trigger == Hook.STATUS_ENDED or Filter.PRESENT in node.conditions or Filter.ABSENT in node.conditions or Filter.CONSUMED in node.conditions
			&"once_per_action": return node.once_per_action or node.trigger not in [Hook.STATUS_ENDED,Hook.DAMAGE_TAKEN,Hook.BLOCK]
	return true

static func parameter_for(node: Resource) -> StringName:
	if node is StatusDefinition: return &"attack_bonus_parameter"
	if node is Modifier: return &"value_parameter"
	if node is EmpowermentModifier: return &"percent_parameter"
	return &""

static func entry_name(item: Resource) -> String:
	if item is PeriodicDamageBehavior: return "Periodic damage"
	if item is MitigationBehavior: return "Mitigation"
	if item is Regeneration: return "Regeneration"
	if item is Modifier: return str(CombatStat.Type.find_key(item.stat)).capitalize()
	if item is EmpowermentModifier: return str(EmpowermentModifier.Stat.find_key(item.stat)).capitalize()
	return ""
