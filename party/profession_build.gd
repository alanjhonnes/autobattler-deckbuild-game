extends RefCounted

const CATALOG = preload("res://content/catalog.tres")
var options: Array[ProfessionDefinition] = []
const TABLE = preload("res://content/progression.tres")
static var MAX_RANK: int = TABLE.prices.size()
var level := 1
var primary: ProfessionDefinition
var secondary: ProfessionDefinition
var equipped: WeaponDefinition
var ranks := {}


func _init(profession: ProfessionDefinition, available: Array[ProfessionDefinition] = []) -> void:
	options.assign(available if not available.is_empty() else CATALOG.professions)
	primary = profession
	equipped = primary.default_weapon


func change_primary(next: ProfessionDefinition) -> void:
	primary = next
	if secondary and secondary.id == next.id:
		secondary = null
	equipped = primary.default_weapon
	var allowed := attributes()
	for key in ranks.keys():
		if key not in allowed:
			ranks.erase(key)


func choose(title: String) -> bool:
	var next: ProfessionDefinition
	if title:
		for option in options:
			if option.id == title and option.id != primary.id:
				next = option
		if not next:
			return false
	if secondary and secondary != next:
		for key in secondary.attributes:
			ranks.erase(key)
	secondary = next
	if equipped not in weapon_options():
		equipped = primary.default_weapon
	return true


func weapon_options() -> Array[WeaponDefinition]:
	var result: Array[WeaponDefinition] = []
	for profession in [primary, secondary]:
		if profession:
			for option in profession.weapons:
				if option not in result:
					result.append(option)
	return result


func equip_weapon(id: StringName) -> bool:
	for option in weapon_options():
		if option.id == id:
			equipped = option
			return true
	return false


func configure(base: CombatantDefinition) -> CombatantDefinition:
	var unit := base.duplicate() as CombatantDefinition
	unit.secondary = secondary
	unit.weapon = equipped
	unit.ranks = ranks.duplicate()
	unit.max_health += TABLE.health_gain * (level - 1)
	return unit


func stats_for(base: CombatantDefinition) -> CombatantState.Stats:
	return CombatantState.Stats.new(configure(base))


func attributes() -> PackedStringArray:
	var keys := primary.attributes.duplicate()
	if secondary:
		keys.append_array(secondary.attributes)
	return keys


func remaining() -> int:
	return _remaining(ranks)


func _remaining(allocation: Dictionary) -> int:
	var points: int = TABLE.budgets[level - 1]
	for rank in allocation.values():
		for i in int(rank):
			points -= TABLE.prices[i]
	return points


func adjust(key: String, step: int) -> bool:
	if key not in attributes() or absi(step) != 1:
		return false
	var rank := int(ranks.get(key, 0)) + step
	if rank < 0 or rank > MAX_RANK or (step > 0 and remaining() < TABLE.prices[rank-1]):
		return false
	ranks[key] = rank
	return true


func tuned(skill: SkillDefinition) -> SkillDefinition:
	if ranks.is_empty():
		return skill
	var copy := skill.duplicate(true) as SkillDefinition
	copy.tune(ranks)
	return copy


func serialize() -> Dictionary:
	return {"primary": String(primary.id), "weapon": String(equipped.id), "secondary": String(secondary.id) if secondary else "", "attributes": ranks.duplicate()}


func restore(data: Variant) -> bool:
	if not data is Dictionary or not data.get("secondary") is String or not data.get("weapon") is String or not data.get("attributes") is Dictionary:
		return false
	if not choose(data.get("secondary","")):
		return false
	var weapon = data.get("weapon")
	if not weapon is String or not equip_weapon(weapon):
		return false
	return restore_ranks(data.attributes)


func restore_ranks(saved: Variant) -> bool:
	if not saved is Dictionary:
		return false
	var restored := {}
	for key in saved:
		var value = saved[key]
		if typeof(value) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(value) or value < 0 or value > MAX_RANK or int(value) != value:
			return false
		if key not in attributes():
			return false
		restored[key] = int(value)
	if _remaining(restored) < 0:
		return false
	ranks = restored
	return true
