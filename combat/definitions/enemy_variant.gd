@tool
extends Resource

## Only base combatants can be parents. Local priorities replace matching keys
## or introduce new slots. A custom order never hides subsequently added slots.
@export var base: CombatantDefinition
@export var local := CombatantDefinition.new()
@export var overrides := PackedStringArray()
@export var numbers := {}
@export var removed := PackedStringArray()
@export var order := PackedStringArray()

const STATS := ["max_health","armor","max_energy","regeneration","max_adrenaline","attack_speed","cast_speed"]
const LINKS := ["weapon","appearance","basic_attack","passive","basic_visual"]
const META := ["family","role","classification","tags","description","scouting"]

static func keys(unit: CombatantDefinition) -> PackedStringArray:
	if unit.slot_keys.size() == unit.priorities.size(): return unit.slot_keys.duplicate()
	var result := PackedStringArray()
	for i in unit.priorities.size(): result.append("original_%d" % i)
	return result

func resolve(parent: CombatantDefinition = base) -> CombatantDefinition:
	if not parent or not local: return null
	var unit := parent.duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL) as CombatantDefinition
	unit.id = local.id
	unit.title = local.title
	unit.archived = local.archived
	for field in overrides:
		if field in LINKS or field in META: unit.set(field,local.get(field))
	for field in STATS:
		if not numbers.has(field): continue
		var spec: Array = numbers[field]
		var previous: Variant = parent.get(field)
		var value := float(spec[1])
		match spec[0]:
			"Add": value += float(previous)
			"Multiply": value *= float(previous)
		unit.set(field,roundi(value) if previous is int else value)
	var slots := {}
	for source: CombatantDefinition in [parent,local]:
		var ids := keys(source)
		for i in ids.size(): slots[ids[i]] = source.priorities[i]
	unit.priorities = []
	unit.slot_keys = PackedStringArray()
	for key in order + PackedStringArray(slots.keys()):
		if key in removed or key not in slots or key in unit.slot_keys: continue
		unit.slot_keys.append(key)
		unit.priorities.append(slots[key])
	return unit.duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL)

## Directory registration is separate from player progression and encounter pools.
static func library() -> Dictionary:
	var result := {}
	for folder in ["res://content/units/", "res://content/enemies/"]:
		for file in ResourceLoader.list_directory(folder):
			if not file.ends_with(".tres"): continue
			var item = load(folder + file)
			if item is CombatantDefinition and not item.primary and not item.archived:
				result[item.id] = item
			elif item and item.get_script() == load("res://combat/definitions/enemy_variant.gd") and item.local and not item.local.archived and item.base:
				result[item.local.id] = item.resolve()
	return result
