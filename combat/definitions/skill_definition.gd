class_name SkillDefinition
extends Resource

@export var targeting: TargetSelector = TargetSelector.new()

enum Timing { WEAPON, CAST, INSTANT }

@export var id: StringName
## Empty requirements make a shared skill available to any profession.
@export var profession: ProfessionDefinition
@export var weapon: WeaponDefinition
@export var title: String
@export var targets_ally := false
@export var timing := Timing.WEAPON
@export var cast_time := 1.0
@export var weapon_speed := 1.0
@export var cooldown := 0.0
@export var aftercast := 0.0
@export var energy_cost := 0
@export var adrenaline_cost := 0
@export var cast_scaling: AttributeScaling
@export var cooldown_scaling: AttributeScaling
@export var visual: SkillVisual = SkillVisual.new()
@export var follows_weapon := false
@export var effects: Array[SkillEffect] = []


func requirement(primary: ProfessionDefinition, secondary: ProfessionDefinition, equipped: WeaponDefinition) -> String:
	if profession and not ((primary and primary.id == profession.id) or (secondary and secondary.id == profession.id)):
		return profession.title + " only"
	if weapon and (not equipped or equipped.id != weapon.id):
		return weapon.title + " required"
	return ""


func tune(ranks: Dictionary) -> void:
	if cast_scaling: cast_time = cast_scaling.apply(cast_time, ranks)
	if cooldown_scaling: cooldown = cooldown_scaling.apply(cooldown, ranks)
	var seen := {}
	for effect in all_effects():
		if not seen.has(effect):
			seen[effect] = true
			effect.tune(ranks)


func scaling_description() -> String:
	var parts := PackedStringArray()
	if cast_scaling: parts.append(cast_scaling.describe(cast_time) + "s")
	if cooldown_scaling: parts.append(cooldown_scaling.describe(cooldown) + "s")
	for effect in effects:
		parts.append_array(effect.scaling_description())
	return "   ·   ".join(parts)


func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if energy_cost < 0 or adrenaline_cost < 0:
		errors.append("costs must be nonnegative")
	for value in [cooldown, aftercast, cast_time, weapon_speed]:
		if not is_finite(value) or value < 0:
			errors.append("timing must be finite and nonnegative")
	if timing == Timing.WEAPON and weapon_speed <= 0:
		errors.append("weapon_speed must be positive")
	if timing == Timing.CAST and cast_time <= 0:
		errors.append("cast_time must be positive")
	for scaling in [cast_scaling, cooldown_scaling]:
		if scaling and not scaling.valid(): errors.append("invalid timing scaling")
	if targeting == null: errors.append("missing targeting policy")
	else: errors.append_array(targeting.validate())
	if visual == null: errors.append("missing visual profile")
	if effects.has(null): errors.append("null effect")
	var visiting := {}
	var visited := {}
	for effect in effects:
		if _cyclic(effect, visiting, visited): errors.append("cyclic effect graph")
	for effect in all_effects():
		if effect == null:
			errors.append("null effect")
		else:
			errors.append_array(effect.validate())
	return errors


func duration(unit: CombatantDefinition) -> float:
	match timing:
		Timing.INSTANT:
			return 0.0
		Timing.CAST:
			return cast_time / unit.cast_speed if unit.cast_speed > 0 else INF
		_:
			var speed := weapon_speed * unit.attack_speed
			return unit.equipment.attack_time / speed if speed > 0 else INF


func relationships() -> Dictionary:
	var result := {}
	for effect in effects:
		var interactions := effect.relationships()
		for kind: StringName in interactions:
			if not result.has(kind):
				result[kind] = []
			result[kind].append(interactions[kind])
	return result



func all_effects() -> Array[SkillEffect]:
	var result: Array[SkillEffect] = []
	var pending: Array[SkillEffect] = effects.duplicate()
	while not pending.is_empty():
		var effect: SkillEffect = pending.pop_front()
		if effect == null or effect in result: continue
		result.append(effect)
		pending.append_array(effect.children())
	return result

func find_effect(identity: StringName) -> SkillEffect:
	for effect in all_effects():
		if effect.key == identity: return effect
	return null


func all_scalings() -> Array[AttributeScaling]:
	var result: Array[AttributeScaling] = []
	if cast_scaling: result.append(cast_scaling)
	if cooldown_scaling: result.append(cooldown_scaling)
	for effect in all_effects():
		result.append_array(effect.scaling_rules())
	return result

func status_title(identity: StringName) -> String:
	for effect in all_effects():
		for status in effect.referenced_statuses():
			if status and status.id == identity: return status.title
	return String(identity)

func _cyclic(effect: SkillEffect, visiting: Dictionary, visited: Dictionary) -> bool:
	if effect == null or visited.has(effect): return false
	if visiting.has(effect): return true
	visiting[effect] = true
	for child in effect.children():
		if _cyclic(child, visiting, visited): return true
	visiting.erase(effect)
	visited[effect] = true
	return false
