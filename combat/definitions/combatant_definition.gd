@tool
class_name CombatantDefinition
extends Resource

@export var passive: ProfessionDefinition.Passive
@export var primary: ProfessionDefinition
@export var secondary: ProfessionDefinition
@export var id: StringName
## Persistent identity is assigned by the party, never derived from display text.
var instance_id: StringName
@export var weapon: WeaponDefinition
# A weapon owns a visual, whose timeline uses the battle clock. Loading the
# fallback at parse time would cycle back into an unfinished SkillVisual.
static var _unarmed: WeaponDefinition
var equipment: WeaponDefinition:
	get:
		if weapon: return weapon
		if primary: return primary.default_weapon
		if not _unarmed: _unarmed = load("res://content/weapons/unarmed.tres")
		return _unarmed
@export var appearance: ActorProfile
@export var basic_visual: SkillVisual
var copy_ids: Array[StringName] = []
var ranks: Dictionary = {}
@export var title: String
@export_group("Enemy authoring")
@export var family := ""
@export var role := ""
@export var classification := ""
@export var tags := ""
@export_multiline var description := ""
@export_multiline var scouting := ""
@export var archived := false
@export_storage var slot_keys := PackedStringArray()
@export_group("")
var attack: int:
	get: return equipment.attack_damage
const ARMOR_K := 100.0
@export_range(0, 1000, 1, "or_greater") var armor := 0
@export var max_health := 150
@export var max_energy := 50
@export var regeneration := 2.0
@export var max_adrenaline := 3
@export var attack_speed := 1.0
@export var cast_speed := 1.0
## Highest priority first. The basic attack is always evaluated last.
@export var priorities: Array[SkillRule] = []
@export var basic_attack: SkillDefinition


static func damage_after_armor(incoming: int, effective_armor: float) -> int:
	return roundi(incoming * ARMOR_K / (ARMOR_K + maxf(0.0, effective_armor)))


## Call on a private graph. An external payload may be shared by several slots.
func scale_enemy_effects(multiplier: float) -> void:
	var skills: Array[SkillDefinition] = [basic_attack]
	for rule in priorities:
		if rule.skill not in skills: skills.append(rule.skill)
	var scaled := {}
	for skill in skills:
		skill.scale_enemy(multiplier,scaled)
