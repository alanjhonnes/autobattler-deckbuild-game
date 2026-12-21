extends RefCounted

## The practice profile starts unlocked. Titles are stable keys for this roster.
const OPTIONS := [
	preload("res://content/professions/warrior.tres"),
	preload("res://content/professions/cleric.tres"),
	preload("res://content/professions/ranger.tres"),
	preload("res://content/professions/paladin.tres"),
	preload("res://content/professions/sorcerer.tres"),
	preload("res://content/professions/warlock.tres")
]
const TABLE = preload("res://content/progression.tres")
const MAX_RANK := 20
var level := 1
var primary: ProfessionDefinition
var secondary: ProfessionDefinition
var weapon_source: ProfessionDefinition
var ranks := {}


func _init(profession: ProfessionDefinition) -> void:
	primary = profession
	weapon_source = primary


func choose(title: String) -> bool:
	var next: ProfessionDefinition
	if title:
		for option in OPTIONS:
			if option.title == title and option.title != primary.title:
				next = option
		if not next:
			return false
	if secondary and secondary != next:
		for key in secondary.attributes:
			ranks.erase(key)
	secondary = next
	if weapon_source != secondary:
		weapon_source = primary
	return true


func equip_weapon(weapon: String) -> bool:
	if weapon == primary.weapon:
		weapon_source = primary
	elif secondary and weapon == secondary.weapon:
		weapon_source = secondary
	else:
		return false
	return true


func configure(base: CombatantDefinition) -> CombatantDefinition:
	var unit := base.duplicate() as CombatantDefinition
	unit.secondary = secondary
	unit.equipped_weapon = weapon_source.weapon
	unit.weapon_time = weapon_source.weapon_time
	unit.ranks = ranks.duplicate()
	unit.max_health += TABLE.health_gain * (level - 1)
	unit.basic_attack = base.basic_attack.duplicate(true)
	unit.basic_attack.effects[0].amount += TABLE.damage_gain * (level - 1)
	return unit


func attributes() -> PackedStringArray:
	var keys := primary.attributes.duplicate()
	if secondary:
		keys.append_array(secondary.attributes)
	return keys


func remaining() -> int:
	var points: int = TABLE.budgets[level - 1]
	for rank in ranks.values():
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
	if ranks.is_empty() or skill.scaling.is_empty():
		return skill
	var copy := skill.duplicate(true) as SkillDefinition
	for path: String in skill.scaling:
		var weights: Dictionary = skill.scaling[path]
		var rank := 0.0
		for key in weights:
			rank += weights[key] * ranks.get(key, 0)
		if path in ["cast_time", "cooldown"]:
			copy.set(path, skill.get(path) * maxf(0.7, 1.0 - 0.015 * rank))
		else:
			var effect := copy.effects[int(path.get_slice(".", 0))]
			var field := path.get_slice(".", 1)
			effect.set(field, roundi(effect.get(field) * (1.0 + 0.1 * rank)))
	return copy


func serialize() -> Dictionary:
	return {"weapon": weapon_source.weapon, "secondary": secondary.title if secondary else "", "attributes": ranks.duplicate()}


func restore(data: Variant) -> bool:
	if not data is Dictionary or not data.get("secondary","") is String:
		return false
	if not choose(data.get("secondary","")):
		return false
	var weapon = data.get("weapon",primary.weapon)
	if not weapon is String or not equip_weapon(weapon):
		return false
	var legacy: bool = data.has("ranks")
	if legacy and data.has("attributes"):
		return false
	var saved = data.get("ranks" if legacy else "attributes", {})
	if not saved is Dictionary:
		return false
	var spent := 0
	for key in saved:
		var value = saved[key]
		if typeof(value) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(value) or value < 0 or value > MAX_RANK or int(value) != value:
			return false
		if legacy:
			if value > 3 or (key != primary.title and (not secondary or key != secondary.title)):
				return false
			spent += int(value * (value + 1) / 2)
		elif key in attributes():
			ranks[key] = int(value)
		else:
			return false
	return spent <= 6 and remaining() >= 0
