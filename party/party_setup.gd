extends RefCounted

const CATALOG = preload("res://content/catalog.tres")
const VERSION := 4
var primary_locked := false
var original: Dictionary[String, CombatantDefinition] = {}
var templates: Dictionary[StringName, CombatantDefinition] = {}
var encounters: Array[EncounterDefinition] = []
const TABLE = preload("res://content/progression.tres")
var level := 1
var encounter_index := 0
var opening_focus := -1

var policy: LoadoutPolicy = CATALOG.loadout
var catalog: ContentCatalog
var starting_rules: Dictionary[StringName, SkillRule] = {}
var copies: Dictionary[StringName, SkillCopy] = {}
var defaults: Dictionary = {}
const Build = preload("res://party/profession_build.gd")
var builds: Dictionary[String, Build] = {}
var source: EncounterDefinition
var roster: Dictionary[String, CombatantDefinition] = {}
var rules: Dictionary[StringName, SkillRule] = {}
var formation: Array[String] = []
var reserved: Array[StringName] = []
var bars: Dictionary = {}
# Passive copies have a stable origin, independent of their current owner.
var passive_pool: Dictionary[String, StringName] = {}
var passive_slots: Dictionary[String, String] = {}
var starting_passive := ""

func add_starting_passive(school: String) -> void:
	var hero := formation[0]
	if school != builds[hero].primary.id:
		return
	starting_passive = school
	grant_passive(hero)

func equipped_passive(hero: String) -> ProfessionDefinition.Passive:
	if not passive_slots.has(hero):
		return null
	return passive_for_copy(passive_slots[hero])

func passive_for_copy(copy: String) -> ProfessionDefinition.Passive:
	var profession := templates[passive_pool[copy]].primary
	if copy.begins_with("choice/"):
		return profession.find_passive(copy.get_slice("/", 1))
	return profession.passive

func _add_choices(origin: String, profession: ProfessionDefinition) -> void:
	for choice in profession.additional_passives:
		passive_pool["choice/%s/%s" % [choice.id, origin]] = profession.id

func grant_passive(hero: String) -> bool:
	var copy := "hero/" + hero
	if not builds.has(hero) or passive_pool.has(copy): return false
	passive_pool[copy] = builds[hero].primary.id
	_add_choices(copy, builds[hero].primary)
	if not passive_slots.has(hero): equip_passive(hero, copy)
	return true

func passive_owner(copy: String) -> String:
	for hero in passive_slots:
		if passive_slots[hero] == copy: return hero
	return ""

func passive_options(hero: String) -> Array[String]:
	var options: Array[String] = [""]
	for copy in passive_pool:
		if passive_pool[copy]==builds[hero].primary.id:
			options.append(copy)
	return options

func passive_labels(hero: String) -> Array[String]:
	var labels: Array[String] = ["Empty"]
	for copy in passive_options(hero):
		if copy.is_empty(): continue
		var holder := passive_owner(copy)
		var title := passive_for_copy(copy).title
		if holder and holder != hero: title += "  ·  Take from " + hero_name(holder)
		elif not holder: title += "  ·  Available"
		labels.append(title)
	return labels

func equip_passive(hero: String, copy: String) -> bool:
	if not builds.has(hero) or copy not in passive_options(hero): return false
	passive_slots.erase(hero)
	if copy:
		passive_slots.erase(passive_owner(copy))
		passive_slots[hero] = copy
	return true


func _init(encounter: EncounterDefinition, content: ContentCatalog = CATALOG) -> void:
	catalog = content
	templates = catalog.playable()
	source = encounter
	policy = catalog.loadout
	encounters.append(source)
	for fight in catalog.encounters:
		if fight != source: encounters.append(fight)
	for unit in source.party:
		var key := String(unit.id)
		var n := 2
		while roster.has(key):
			key = "%s#%d" % [unit.id, n]
			n += 1
		roster[key] = unit
		original[key] = unit
		defaults[key] = []
		for rule in unit.priorities:
			defaults[key].append(acquire(rule))
	for rule in catalog.reserve:
		acquire(rule)
	starting_rules = rules.duplicate()
	reset()


func acquire(rule: SkillRule) -> StringName:
	var key := rule.skill.id
	var n := 2
	while copies.has(key):
		key = StringName("%s#%d" % [rule.skill.id, n])
		n += 1
	copies[key] = SkillCopy.new(key, rule)
	rules[key] = rule
	return key


func limit() -> int:
	return policy.active_slots


func set_level(value: int) -> void:
	level = clampi(value, 1, TABLE.max_level)
	for build in builds.values():
		build.level = level
		if build.remaining() < 0:
			build.ranks.clear()


func reset() -> void:
	if primary_locked:
		return
	roster = original.duplicate()
	rules = starting_rules.duplicate()
	copies.clear()
	for identity in rules:
		copies[identity] = SkillCopy.new(identity, rules[identity])
	level = 1
	opening_focus = -1
	reserved.clear()
	formation.clear()
	bars.clear()
	builds.clear()
	passive_pool.clear()
	passive_slots.clear()
	for key in roster:
		builds[key] = Build.new(roster[key].primary, catalog.professions)
		formation.append(key)
		bars[key] = defaults[key].duplicate()
		grant_passive(key)
	for profession in catalog.professions:
		if profession.id not in passive_pool.values():
			passive_pool["reserve/" + String(profession.id)] = profession.id
			_add_choices("reserve/" + String(profession.id), profession)


func owner(id: StringName) -> String:
	for hero in formation:
		if id in bars[hero]:
			return hero
	return ""


func _template(hero: String, id: StringName) -> CombatantDefinition:
	# Keep authored variants and duplicate heroes when returning to their base.
	if original[hero].primary.id == id:
		return original[hero]
	return templates.get(id)


func set_primary(hero: String, id: StringName) -> bool:
	if primary_locked or not builds.has(hero) or builds[hero].primary.id == id:
		return false
	var base := _template(hero,id)
	if not base:
		return false
	roster[hero] = base
	builds[hero].change_primary(base.primary)
	passive_slots.erase(hero)
	for copy in passive_options(hero):
		if copy and not passive_owner(copy):
			equip_passive(hero, copy)
			break
	_release_incompatible(hero)
	# Only take unclaimed copies. Retain player priorities and manual flags.
	for starter in base.priorities:
		if bars[hero].size() >= limit():
			break
		var present := false
		for owned in bars[hero]:
			if rules[owned].skill.id == starter.skill.id:
				present = true
				break
		if present:
			continue
		for key in rules:
			if rules[key].skill.id == starter.skill.id and owner(key).is_empty():
				equip(hero,key)
				break
	return true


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
	var reason := rules[id].skill.requirement(build.primary,build.secondary,build.equipped)
	if reason:
		return reason
	if bars[hero].size() >= limit() and owner(id) != hero:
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


func combatant(hero: String) -> CombatantDefinition:
	var build := builds[hero]
	var unit := build.configure(roster[hero])
	unit.instance_id = StringName(hero)
	unit.title = hero_name(hero)
	unit.copy_ids.assign(bars[hero])
	unit.passive = equipped_passive(hero)
	var order: Array[SkillRule] = []
	for id in bars[hero]:
		var rule := rules[id].duplicate() as SkillRule
		rule.skill = build.tuned(rule.skill)
		rule.manual_only = id in reserved
		order.append(rule)
	unit.priorities = order
	return unit


func snapshot() -> EncounterDefinition:
	var result := EncounterDefinition.new()
	var fight := encounters[encounter_index]
	result.opening_focus = opening_focus
	result.loadout = policy
	result.id = fight.id
	result.title = fight.title
	result.scouting = fight.scouting
	result.scouting_parameters = fight.scouting_parameters
	result.enemies.assign(fight.enemies)
	for hero in formation:
		result.party.append(combatant(hero))
	return result


## Stage zero uses the chosen opener. Repeated templates stay immutable.
func route(count: int = TABLE.length, practice := false) -> Array[EncounterDefinition]:
	var first := snapshot()
	var fights: Array[EncounterDefinition] = []
	for offset in count:
		var template := encounters[(encounter_index + offset) % encounters.size()]
		var fight := EncounterDefinition.new()
		fight.loadout = policy
		fight.id = template.id
		fight.title = template.title
		fight.scouting = template.scouting
		fight.scouting_parameters = template.scouting_parameters
		fight.opening_focus = opening_focus if offset == 0 else -1
		fight.party.assign(first.party)
		fight.enemy_level = clampi(TABLE.scheduled(level, offset) + template.level_offset, 1, TABLE.max_level)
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
	var identities := {}
	for key in copies:
		identities[String(key)] = String(copies[key].rule.skill.id)
	return {"version":VERSION, "passives":passive_slots.duplicate(), "copies":identities, "level":level, "professions": choices, "reserved": reserved.duplicate(), "opening_focus": opening_focus, "encounter": String(encounters[encounter_index].id), "formation": formation.duplicate(), "bars": bars.duplicate(true)}


func restore(data: Variant, include_reserves := true) -> bool:
	if not data is Dictionary or not data.get("formation") is Array or not data.get("bars") is Dictionary:
		return false
	if (data.get("version") != 2 and data.get("version") != 3 and data.get("version") != VERSION) or not data.get("copies") is Dictionary:
		return false
	var next_rules: Dictionary[StringName, SkillRule] = {}
	var next_copies: Dictionary[StringName, SkillCopy] = {}
	for key in data.copies:
		if not key is String or key.is_empty() or not data.copies[key] is String:
			return false
		var preset: SkillRule
		for current in starting_rules.values():
			if current.skill.id == data.copies[key]:
				preset = current
				break
		if preset == null:
			return false
		next_rules[StringName(key)] = preset
		next_copies[StringName(key)] = SkillCopy.new(StringName(key), preset)
	if include_reserves and data.version < VERSION:
		# Existing parties gain the new reserve skills without changing bars.
		for key in starting_rules:
			if not next_rules.has(key):
				next_rules[key] = starting_rules[key]
				next_copies[key] = SkillCopy.new(key, starting_rules[key])
	if data.formation.size() != roster.size():
		return false
	var saved_level = data.get("level", 1)
	if typeof(saved_level) not in [TYPE_INT, TYPE_FLOAT] or saved_level < 1 or saved_level > TABLE.max_level or int(saved_level) != saved_level:
		return false
	var choices = data.get("professions",{})
	if not choices is Dictionary:
		return false
	for key in choices:
		if not roster.has(key):
			return false
	var candidates: Dictionary[String, Build] = {}
	var next_roster: Dictionary[String, CombatantDefinition] = original.duplicate()
	var next: Dictionary = {}
	var seen := {}
	for hero in data.formation:
		if not hero is String or not roster.has(hero) or next.has(hero):
			return false
		var choice = choices.get(hero)
		if not choice is Dictionary:
			return false
		var primary = choice.get("primary",String(original[hero].primary.id) if data.version == 2 else null)
		if not primary is String:
			return false
		var base := _template(hero,primary)
		if not base or (primary_locked and base.primary.id != roster[hero].primary.id):
			return false
		next_roster[hero] = base
		var build := Build.new(base.primary, catalog.professions)
		build.level = int(saved_level)
		if not build.restore(choices.get(hero,{})):
			return false
		candidates[hero] = build
		var bar = data.bars.get(hero)
		if not bar is Array or bar.size() > limit():
			return false
		next[hero] = []
		for key in bar:
			if typeof(key) not in [TYPE_STRING, TYPE_STRING_NAME]:
				return false
			var id := StringName(key)
			if not next_rules.has(id) or seen.has(id) or next_rules[id].skill.requirement(build.primary,build.secondary,build.equipped) != "":
				return false
			next[hero].append(id)
			seen[id] = true
	var selected: Dictionary[String, String] = {}
	var equipped = data.get("passives", {})
	if not equipped is Dictionary: return false
	for hero in equipped:
		if not hero is String or not candidates.has(hero): return false
		var copy = equipped[hero]
		if not copy is String or not passive_pool.has(copy) or copy in selected.values(): return false
		if passive_pool[copy]!=candidates[hero].primary.id: return false
		selected[hero] = copy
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
	var next_encounter := -1
	for i in encounters.size():
		if encounters[i].id == data.get("encounter", ""): next_encounter = i
	if next_encounter < 0: return false
	level = int(saved_level)
	roster = next_roster
	rules = next_rules
	copies = next_copies
	builds = candidates
	passive_slots = selected
	reserved = manual
	encounter_index = next_encounter
	opening_focus = -1
	var focus = data.get("opening_focus",-1)
	if typeof(focus) in [TYPE_INT,TYPE_FLOAT] and focus >= 0 and focus < encounters[encounter_index].enemies.size():
		opening_focus = int(focus)
	formation.assign(data.formation)
	bars = next
	return true


func hero_name(identity: String) -> String:
	var unit: CombatantDefinition = roster[identity]
	var count := 0
	var ordinal := 0
	for key in roster:
		if roster[key].id == unit.id:
			count += 1
			if key == identity: ordinal = count
	return unit.title + (" " + str(ordinal) if count > 1 else "")
