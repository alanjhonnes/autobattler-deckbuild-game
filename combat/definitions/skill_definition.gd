class_name SkillDefinition
extends Resource

enum Pattern { SINGLE, REAR, ALL, SELF }
@export var pattern := Pattern.SINGLE

enum Timing { WEAPON, CAST, INSTANT }

@export var id: StringName
## Empty requirements make a shared skill available to any profession.
@export var profession: String
@export var weapon: String
@export var title: String
@export var targets_ally := false
@export var timing := Timing.WEAPON
@export var cast_time := 1.0
@export var weapon_speed := 1.0
@export var cooldown := 0.0
@export var aftercast := 0.0
@export var energy_cost := 0
@export var adrenaline_cost := 0
## Attribute weights per parameter. Effect paths use zero-based indexes.
@export var scaling: Dictionary = {}
@export var effects: Array[SkillEffect] = []


func requirement(primary: ProfessionDefinition, secondary: ProfessionDefinition, equipped_weapon: String) -> String:
	if profession and not ((primary and primary.title == profession) or (secondary and secondary.title == profession)):
		return profession + " only"
	if weapon and equipped_weapon != weapon:
		return "Sword required" if weapon == "Two-handed sword" else weapon + " required"
	return ""


func duration(unit: CombatantDefinition) -> float:
	match timing:
		Timing.INSTANT:
			return 0.0
		Timing.CAST:
			return cast_time / unit.cast_speed if unit.cast_speed > 0 else INF
		_:
			var speed := weapon_speed * unit.attack_speed
			return unit.weapon_time / speed if speed > 0 else INF


func relationships() -> Dictionary:
	var result := {}
	for effect in effects:
		var interactions := effect.relationships()
		for kind: StringName in interactions:
			if not result.has(kind):
				result[kind] = []
			result[kind].append(interactions[kind])
	return result
