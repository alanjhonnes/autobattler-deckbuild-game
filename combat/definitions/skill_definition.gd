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
@export var activation_requirement: CombatCondition
@export var adrenaline_cost := 0
@export var cast_scaling: AttributeScaling
@export var cooldown_scaling: AttributeScaling
@export var visual: SkillVisual = SkillVisual.new()
@export var follows_weapon := false
@export var tags: Array[StringName] = []
@export var effects: Array[SkillEffect] = []


func gameplay_tags(basic := false) -> Array[StringName]:
	var result := tags.duplicate()
	if basic: result.append(GameplayTag.BASIC)
	match timing:
		Timing.WEAPON:
			result.append(GameplayTag.ATTACK)
			if not basic: result.append(GameplayTag.WEAPON)
		Timing.CAST: result.append(GameplayTag.SPELL)
		Timing.INSTANT: result.append(GameplayTag.INSTANT)
	for effect in all_effects():
		for tag in effect.gameplay_tags():
			if tag not in result: result.append(tag)
	return result


func requirement(primary: ProfessionDefinition, secondary: ProfessionDefinition, equipped: WeaponDefinition) -> String:
	if profession and not ((primary and primary.id == profession.id) or (secondary and secondary.id == profession.id)):
		return profession.title + " only"
	if weapon and (not equipped or equipped.id != weapon.id):
		return weapon.title + " required"
	return ""


const Value = preload("res://combat/definitions/scalable_value.gd")

func scalable_values() -> Array[Value]:
	return [Value.new(cast_time, cast_scaling, func(v: float): cast_time = v, Value.Unit.SECONDS,Value.Role.ACTIVATION),
		Value.new(cooldown, cooldown_scaling, func(v: float): cooldown = v, Value.Unit.SECONDS,Value.Role.COOLDOWN)]

## Godot duplicate(true) retains external effects. Copy the entire graph in one operation
## so references shared by multiple branches remain shared in the private graph.
func private_copy() -> SkillDefinition:
	var copy := duplicate_deep(Resource.DEEP_DUPLICATE_ALL) as SkillDefinition
	copy.weapon = weapon
	copy.profession = profession
	return copy

func prepared(ranks: Dictionary) -> SkillDefinition:
	if ranks.is_empty(): return self
	var copy := private_copy()
	copy.tune(ranks)
	return copy

## Unit preparation shares the visited set across slots. Scouting uses a private copy.
func scale_enemy(multiplier: float, scaled: Dictionary) -> void:
	for effect in all_effects():
		if scaled.has(effect): continue
		scaled[effect] = true
		effect.scale_enemy(multiplier)

func tune(ranks: Dictionary) -> void:
	for value in scalable_values():
		value.tune(ranks)
	for effect in all_effects():
		effect.tune(ranks)


func scaling_description() -> String:
	var parts := Value.descriptions(scalable_values())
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
	errors.append_array(Value.errors(scalable_values()))
	if tags.has(&""): errors.append("Empty gameplay tag")
	if targeting == null: errors.append("missing targeting policy")
	else: errors.append_array(targeting.validate())
	if visual == null: errors.append("missing visual profile")
	else: errors.append_array(visual.validate())
	if activation_requirement and not activation_requirement.valid(): errors.append("Invalid activation requirement")
	errors.append_array(validate_graph(effects))
	for effect in all_effects():
		for status in effect.referenced_statuses():
			if status and status.category == StatusDefinition.Category.STANCE:
				if timing != Timing.INSTANT or not targets_ally or not targeting or targeting.pattern != TargetSelector.Pattern.SELF:
					errors.append("Stances must be instant and self-targeted")
	return errors

static func validate_graph(roots: Array[SkillEffect], event_allowed := false) -> PackedStringArray:
	var errors := PackedStringArray()
	if roots.is_empty(): errors.append("Missing executable effect")
	var visiting := {}
	var visited := {}
	var keys := {}
	for effect in roots:
		if _cyclic(effect, visiting, visited): errors.append("cyclic effect graph")
	for effect: SkillEffect in visited:
		if effect.key:
			if keys.has(effect.key): errors.append("Duplicate effect key " + String(effect.key))
			keys[effect.key] = true
		if effect.formula() and not effect.formula().valid(event_allowed): errors.append("Invalid effect formula")
		if effect is ConditionalEffect and effect.condition and not effect.condition.valid(true,event_allowed): errors.append("Invalid condition context")
		errors.append_array(effect.validate())
	if roots.has(null): errors.append("null effect")
	return errors


func duration(unit: CombatantDefinition) -> float:
	return CombatantState.Stats.new(unit).activation_time(self)


## Ordered traversal retains repeated effect occurrences. Tuning uses all_effects().
func occurrences() -> Array[SkillEffect]:
	var ordered: Array[SkillEffect] = []
	for effect in effects: _visit(effect,ordered,[])
	return ordered

static func _visit(effect: SkillEffect, ordered: Array[SkillEffect], path: Array) -> void:
	if not effect or effect in path: return
	ordered.append(effect)
	path.append(effect)
	for child in effect.children(): _visit(child,ordered,path)
	path.pop_back()

func links() -> Array[SkillEffect.Relationship]:
	var records: Array[SkillEffect.Relationship] = []
	for effect in occurrences(): records.append_array(effect.links())
	return records

## Compatibility projection for status lookups.
func relationships() -> Dictionary:
	var result := {}
	for link in links():
		var kind: StringName = SkillEffect.RELATIONS[link.kind]
		result.get_or_add(kind,[]).append(link.status.id)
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
	if identity.is_empty(): return null
	for effect in all_effects():
		if effect.key == identity: return effect
	return null


func bindings() -> Array[Value]:
	var values := scalable_values()
	for effect in all_effects(): values.append_array(effect.scalable_values())
	return values

func all_scalings() -> Array[AttributeScaling]:
	var result := Value.rules(scalable_values())
	for effect in all_effects():
		result.append_array(effect.scaling_rules())
	return result

func status_title(identity: StringName) -> String:
	for effect in all_effects():
		for status in effect.referenced_statuses():
			if status and status.id == identity: return status.title
	return String(identity)

static func _cyclic(effect: SkillEffect, visiting: Dictionary, visited: Dictionary) -> bool:
	if effect == null or visited.has(effect): return false
	if visiting.has(effect): return true
	visiting[effect] = true
	for child in effect.children():
		if not child: return true
		if _cyclic(child, visiting, visited): return true
	visiting.erase(effect)
	visited[effect] = true
	return false
