@tool
class_name ContentCatalog
extends Resource
const Usage = preload("status_usage.gd")
@export var professions: Array[ProfessionDefinition] = []
@export var weapons: Array[WeaponDefinition] = []
@export var statuses: Array[StatusDefinition] = []
@export var skills: Array[SkillDefinition] = []
@export var units: Array[CombatantDefinition] = []
@export var encounters: Array[EncounterDefinition] = []
## Player-facing entries are independent of the number of copies in a party.
@export var collectibles: Array[SkillRule] = []
@export var starting_knowledge := PackedStringArray()
@export var discovery_hints: Dictionary[StringName, String] = {}
@export var reserve: Array[SkillRule] = []
@export var loadout: LoadoutPolicy
@export var progression: Resource

## Registered units with a primary double as playable templates.
func playable() -> Dictionary[StringName, CombatantDefinition]:
	var result: Dictionary[StringName, CombatantDefinition] = {}
	for unit in units:
		if unit and unit.primary:
			result[unit.primary.id] = unit
	return result


func find_profession(id: StringName) -> ProfessionDefinition:
	for entry in professions:
		if entry.id == id:
			return entry
	return null

func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	for group in [professions, weapons, statuses, skills, units, encounters]:
		var seen := {}
		for entry in group:
			if entry == null:
				errors.append("catalog: null entry")
				continue
			var label: String = entry.resource_path if entry.resource_path else str(entry.id)
			if entry.id.is_empty() or seen.has(entry.id):
				errors.append(label + ": missing or duplicate id")
			seen[entry.id] = true
			if entry.title.is_empty(): errors.append(label + ": title missing")
			if entry.has_method("validate"):
				for issue in entry.validate():
					errors.append(label + ": " + issue)
	var passive_ids := {}
	for profession in professions:
		if not profession: continue
		for passive in profession.passives():
			if not passive or not passive.valid() or passive_ids.has(passive.id):
				errors.append(profession.resource_path + ": invalid or duplicate passive")
			else:
				passive_ids[passive.id] = true
				_validate_reactions(passive.reactions,profession.resource_path,errors)
		if profession.default_weapon not in weapons or profession.default_weapon not in profession.weapons:
			errors.append(profession.resource_path + ": invalid default_weapon")
		for weapon in profession.weapons:
			if weapon not in weapons: errors.append(profession.resource_path + ": weapon not registered")
	for status in statuses:
		if not status: continue
		_validate_reactions(status.reactions,status.resource_path,errors)
		if status.attack_condition:
			for dependency in Usage.condition_statuses(status.attack_condition):
				if dependency not in statuses: errors.append(status.resource_path + ": unknown Attack condition status")
	var attributes := {}
	for profession in professions:
		if profession:
			for key in profession.attributes: attributes[StringName(key)] = true
	for skill in skills:
		if not skill: continue
		if skill.activation_requirement:
			for required in Usage.condition_statuses(skill.activation_requirement):
				if required not in statuses: errors.append("Unregistered requirement status")
		for binding in skill.scalable_values():
			for status in binding.parameter.dependencies():
				if status not in statuses: errors.append("Unregistered action formula status")
		for scaling in skill.all_scalings():
			for key in scaling.weights:
				if not attributes.has(key): errors.append(skill.resource_path + ": unknown scaling attribute " + String(key))
		if skill.profession and skill.profession not in professions:
			errors.append(skill.resource_path + ": profession not registered")
		if skill.weapon and skill.weapon not in weapons:
			errors.append(skill.resource_path + ": weapon not registered")
		for effect in skill.all_effects(true):
			for status in Usage.effect_statuses(effect):
				if status not in statuses: errors.append(skill.resource_path + ": status not registered")
	var templates := {}
	for entry in units:
		if not entry: continue
		if entry.primary:
			if templates.has(entry.primary.id):
				errors.append(entry.resource_path + ": duplicate primary template")
			templates[entry.primary.id] = true
		if entry.max_health <= 0 or entry.basic_attack == null:
			errors.append(entry.resource_path + ": max_health/basic_attack invalid")
		elif entry.basic_attack not in skills:
			errors.append(entry.resource_path + ": basic_attack not registered")
		if not entry.appearance: errors.append(entry.resource_path + ": appearance missing")
		if entry.equipment not in weapons: errors.append(entry.resource_path + ": equipment not registered")
		if entry.primary and entry.primary not in professions:
			errors.append(entry.resource_path + ": primary not registered")
		for rule in entry.priorities:
			if not rule or rule.skill not in skills:
				errors.append(entry.resource_path + ": priorities contains unregistered skill")
	for fight in encounters:
		if not fight: continue
		for unit in fight.party + fight.enemies:
			if unit not in units:
				errors.append(fight.resource_path + ": unit not registered")
	var entries := {}
	for rule in collectibles:
		if not rule or not rule.skill or rule.skill.id in entries:
			errors.append("missing or duplicate collectible skill")
			continue
		entries[rule.skill.id] = true
	for id in starting_knowledge:
		if not entries.has(id):
			errors.append("unknown starting skill " + id)
	var presets: Array[SkillRule] = reserve.duplicate()
	presets.append_array(collectibles)
	for unit in units:
		if unit: presets.append_array(unit.priorities)
	for rule in presets:
		if not rule or rule.skill not in skills:
			errors.append("catalog.rules: unregistered skill")
		else:
			for condition in rule.conditions:
				if not condition: errors.append(rule.resource_path + ": null AI condition")
				else:
					errors.append_array(condition.validate())
					for status in condition.referenced_statuses():
						if status not in statuses: errors.append(rule.resource_path + ": AI status not registered")
			for ranking in rule.rankings:
				if not ranking: errors.append(rule.resource_path + ": null ranking")
				elif ranking.kind in [TargetRanking.Kind.HIGHEST_QUERY,TargetRanking.Kind.LOWEST_QUERY]:
					if not ranking.query or not ranking.query.valid() or ranking.measure not in StatusQuery.Measure.values() or (ranking.query.status and ranking.query.status not in statuses):
						errors.append(rule.resource_path + ": invalid ranking query")
				elif ranking.kind == TargetRanking.Kind.MISSING_STATUS and (not ranking.status or ranking.status not in statuses):
					errors.append(rule.resource_path + ": missing or unregistered ranking status")

	if not loadout or not loadout.accepts(loadout.active_slots):
		errors.append("catalog.loadout: invalid limit")
	if not progression or not progression.valid():
		errors.append("catalog.progression: invalid table")
	return errors


func _validate_reactions(rules: Array[TriggeredReaction], path: String, errors: PackedStringArray) -> void:
	for rule in rules:
		if not rule: continue
		if rule.condition:
			for dependency in Usage.condition_statuses(rule.condition):
				if dependency not in statuses: errors.append(path + ": trigger condition status not registered")
		if rule.status and Usage.reads(rule,&"status") and rule.status not in statuses: errors.append(path + ": trigger status not registered")
		var graph := SkillDefinition.new()
		graph.effects = rule.effects
		for effect in graph.all_effects(true):
			for status in Usage.effect_statuses(effect):
				if status not in statuses: errors.append(path + ": payload status not registered")
