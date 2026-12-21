extends RefCounted

## Local practice roster. Only identifiers and order are saved.
const ALTERNATIVES := [
	preload("res://content/encounters/bombardier.tres"),
	preload("res://content/encounters/burrowers.tres")
]
var encounters: Array[EncounterDefinition] = []
const TABLE = preload("res://content/progression.tres")
var level := 1
var encounter_index := 0
var opening_focus := -1

const RESERVE := [
	preload("res://content/skills/sweep.tres"),
	preload("res://content/skills/brace.tres"),
	preload("res://content/skills/keen_strike.tres"),
	preload("res://content/skills/quick_strike.tres"),
	preload("res://content/skills/heavy_blow.tres"),
	preload("res://content/skills/venom_dart.tres"),
	preload("res://content/skills/rally.tres"),
	preload("res://content/skills/fireball.tres"),
	preload("res://content/skills/silence.tres")
]
const LIMIT := 5
const Build = preload("res://party/profession_build.gd")
var builds: Dictionary[String, Build] = {}
var source: EncounterDefinition
var roster: Dictionary[String, CombatantDefinition] = {}
var rules: Dictionary[StringName, SkillRule] = {}
var formation: Array[String] = []
var reserved: Array[StringName] = []
var bars: Dictionary = {}


func _init(encounter: EncounterDefinition) -> void:
	source = encounter
	encounters.append(source)
	encounters.append_array(ALTERNATIVES)
	for unit in source.party:
		roster[unit.title] = unit
		for rule in unit.priorities:
			rules[rule.skill.id] = rule
	for skill in RESERVE:
		var rule := SkillRule.new()
		rule.skill = skill
		if skill.id == &"brace":
			rule.avoid_status = &"Guard"
		if skill.id == &"silence":
			rule.interrupt_charge = true
		if skill.id == &"rally":
			rule.lowest_health = true
			rule.max_health_ratio = 0.85
		rules[skill.id] = rule
	reset()


func set_level(value: int) -> void:
	level = clampi(value, 1, 20)
	for build in builds.values():
		build.level = level
		if build.remaining() < 0:
			build.ranks.clear()


func reset() -> void:
	level = 1
	opening_focus = -1
	reserved.clear()
	formation.clear()
	bars.clear()
	for unit in source.party:
		builds[unit.title] = Build.new(unit.primary)
		formation.append(unit.title)
		bars[unit.title] = []
		for rule in unit.priorities:
			bars[unit.title].append(rule.skill.id)


func owner(id: StringName) -> String:
	for hero in formation:
		if id in bars[hero]:
			return hero
	return ""


func set_secondary(hero: String, title: String) -> bool:
	if not builds.has(hero) or not builds[hero].choose(title):
		return false
	_release_incompatible(hero)
	return true


func set_weapon(hero: String, weapon: String) -> bool:
	if not builds.has(hero) or not builds[hero].equip_weapon(weapon):
		return false
	_release_incompatible(hero)
	return true


func _release_incompatible(hero: String) -> void:
	for id in bars[hero].duplicate():
		if restriction(hero,id):
			unequip(id)


func restriction(hero: String, id: StringName) -> String:
	if not rules.has(id) or not roster.has(hero):
		return "Unknown skill or hero"
	var build := builds[hero]
	var reason := rules[id].skill.requirement(build.primary,build.secondary,build.weapon_source.weapon)
	if reason:
		return reason
	if bars[hero].size() >= LIMIT and owner(id) != hero:
		return "Bar full"
	return ""


func equip(hero: String, id: StringName, index := -1) -> bool:
	if not restriction(hero,id).is_empty():
		return false
	var previous := owner(id)
	if previous == hero and index < 0:
		return false
	if previous:
		bars[previous].erase(id)
	var bar: Array = bars[hero]
	bar.insert(bar.size() if index < 0 else mini(index,bar.size()),id)
	return true


func toggle_manual(id: StringName) -> void:
	if reserved.has(id):
		reserved.erase(id)
	elif owner(id):
		reserved.append(id)


func unequip(id: StringName) -> void:
	var hero := owner(id)
	if hero:
		bars[hero].erase(id)
		reserved.erase(id)


func snapshot() -> EncounterDefinition:
	var result := EncounterDefinition.new()
	var fight := encounters[encounter_index]
	result.opening_focus = opening_focus
	result.title = fight.title
	result.scouting = fight.scouting
	result.enemies.assign(fight.enemies)
	for hero in formation:
		var build := builds[hero]
		var unit := build.configure(roster[hero])
		var order: Array[SkillRule] = []
		for id in bars[hero]:
			var rule := rules[id].duplicate() as SkillRule
			rule.skill = build.tuned(rule.skill)
			rule.manual_only = id in reserved
			order.append(rule)
		unit.priorities = order
		result.party.append(unit)
	return result


## Stage zero uses the chosen opener. Repeated templates stay immutable.
func route(count: int = TABLE.length, practice := false) -> Array[EncounterDefinition]:
	var first := snapshot()
	var fights: Array[EncounterDefinition] = []
	for offset in count:
		var template := encounters[(encounter_index + offset) % encounters.size()]
		var fight := EncounterDefinition.new()
		fight.title = template.title
		fight.scouting = template.scouting
		fight.opening_focus = opening_focus if offset == 0 else -1
		fight.party.assign(first.party)
		fight.enemy_level = clampi(TABLE.scheduled(level, offset) + template.level_offset, 1, 20)
		var scaled := {}
		for enemy in template.enemies:
			if not scaled.has(enemy):
				scaled[enemy] = enemy if practice else TABLE.enemy(enemy, fight.enemy_level)
			fight.enemies.append(scaled[enemy])
		fights.append(fight)
	return fights


func serialize() -> Dictionary:
	var choices := {}
	for hero in formation:
		choices[hero] = builds[hero].serialize()
	return {"level":level, "professions": choices, "reserved": reserved.duplicate(), "opening_focus": opening_focus, "encounter": encounters[encounter_index].resource_path, "formation": formation.duplicate(), "bars": bars.duplicate(true)}


func restore(data: Variant) -> bool:
	if not data is Dictionary or not data.get("formation") is Array or not data.get("bars") is Dictionary:
		return false
	# Upgrade the original two-member practice save without changing priorities.
	if data.formation.size() == 2 and roster.has("Cleric") and not data.bars.has("Cleric") and not data.formation.has("Cleric"):
		data = data.duplicate(true)
		data.formation.append("Cleric")
		data.bars["Cleric"] = []
		for rule in roster["Cleric"].priorities:
			data.bars["Cleric"].append(rule.skill.id)
	if data.formation.size() != roster.size():
		return false
	var saved_level = data.get("level", 1)
	if typeof(saved_level) not in [TYPE_INT, TYPE_FLOAT] or saved_level < 1 or saved_level > 20 or int(saved_level) != saved_level:
		return false
	var choices = data.get("professions",{})
	if not choices is Dictionary:
		return false
	for key in choices:
		if not roster.has(key):
			return false
	var candidates: Dictionary[String, Build] = {}
	var next: Dictionary = {}
	var seen := {}
	for hero in data.formation:
		if not hero is String or not roster.has(hero) or next.has(hero):
			return false
		var build := Build.new(roster[hero].primary)
		build.level = int(saved_level)
		if not build.restore(choices.get(hero,{})):
			return false
		candidates[hero] = build
		var bar = data.bars.get(hero)
		if not bar is Array or bar.size() > LIMIT:
			return false
		next[hero] = []
		for key in bar:
			if typeof(key) not in [TYPE_STRING, TYPE_STRING_NAME]:
				return false
			var id := StringName(key)
			if not rules.has(id) or seen.has(id) or rules[id].skill.requirement(build.primary,build.secondary,build.weapon_source.weapon) != "":
				return false
			next[hero].append(id)
			seen[id] = true
	var manual: Array[StringName] = []
	var saved = data.get("reserved", [])
	if not saved is Array:
		return false
	for key in saved:
		if typeof(key) not in [TYPE_STRING, TYPE_STRING_NAME]:
			return false
		var id := StringName(key)
		if not seen.has(id) or manual.has(id):
			return false
		manual.append(id)
	level = int(saved_level)
	builds = candidates
	reserved = manual
	encounter_index = 0
	for i in encounters.size():
		if encounters[i].resource_path == data.get("encounter", ""):
			encounter_index = i
	opening_focus = -1
	var focus = data.get("opening_focus",-1)
	if typeof(focus) in [TYPE_INT,TYPE_FLOAT] and focus >= 0 and focus < encounters[encounter_index].enemies.size():
		opening_focus = int(focus)
	formation.assign(data.formation)
	bars = next
	return true
