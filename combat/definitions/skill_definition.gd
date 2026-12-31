@tool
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
@export var cast_time_parameter := ScalableParameter.new(1)
var cast_time: float:
	get: return cast_time_parameter.base
	set(value): cast_time_parameter.base = value
@export var weapon_speed := 1.0
@export var cooldown_parameter := ScalableParameter.new(0)
var cooldown: float:
	get: return cooldown_parameter.base
	set(value): cooldown_parameter.base = value
@export var aftercast := 0.0
@export var energy_cost_parameter := ScalableParameter.new(0)
var energy_cost: int:
	get: return roundi(energy_cost_parameter.base)
	set(value): energy_cost_parameter.base = value
@export var activation_requirement: CombatCondition
@export var adrenaline_cost_parameter := ScalableParameter.new(0)
var adrenaline_cost: int:
	get: return roundi(adrenaline_cost_parameter.base)
	set(value): adrenaline_cost_parameter.base = value
@export var visual: SkillVisual = SkillVisual.new()
@export var follows_weapon := false
@export_flags("Attack", "Spell", "Stance", "Shout", "Signet", "Sigil", "Enhancement", "Imbuement", "Curse", "Enchantment", "Flash Enchantment", "Seal", "Buff") var type_flags := 0:
	set(value):
		type_flags = value
		if Engine.is_editor_hint(): notify_property_list_changed()

@export_custom(PROPERTY_HINT_NONE, "", PROPERTY_USAGE_EDITOR | PROPERTY_USAGE_READ_ONLY)
var inherited_types: String:
	get: return SkillTypeRegistry.labels(type_flags,true)

@export var tags: Array[StringName] = []
@export var effects: Array[SkillEffect] = []


func gameplay_tags(basic := false) -> Array[StringName]:
	var result := tags.duplicate()
	if basic: result.append(GameplayTag.BASIC)
	for kind in SkillTypeRegistry.resolve(type_flags):
		if kind not in result: result.append(kind)
	if basic and GameplayTag.ATTACK not in result: result.append(GameplayTag.ATTACK)
	if timing == Timing.WEAPON and not basic: result.append(GameplayTag.WEAPON)
	if timing == Timing.INSTANT: result.append(GameplayTag.INSTANT)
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
	return [Value.new(cast_time_parameter, Value.Unit.SECONDS, Value.Role.ACTIVATION),
		Value.new(cooldown_parameter, Value.Unit.SECONDS, Value.Role.COOLDOWN),
		Value.new(energy_cost_parameter, Value.Unit.COUNT, Value.Role.ENERGY),
		Value.new(adrenaline_cost_parameter, Value.Unit.COUNT, Value.Role.ADRENALINE)]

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

func tune(ranks: Dictionary, seen := {}) -> void:
	for value in scalable_values():
		value.tune(ranks,seen)
	for effect in all_effects(true):
		if effect is ApplyStatusEffect and effect.status and (effect.status.reactions or effect.status.scalable_values()):
			effect.status.trigger_ranks = ranks.duplicate()
		effect.tune(ranks,seen)

## Prepare isolated status/passive payloads without walking back through status
## references used only as filters. Reuse the same visited set across all rules.
static func tune_reactions(rules: Array[TriggeredReaction], ranks: Dictionary, seen := {}) -> void:
	if ranks.is_empty() or rules.is_empty(): return
	var graph := SkillDefinition.new()
	for rule in rules: graph.effects.append_array(rule.effects)
	graph.tune(ranks,seen)


func scaling_description() -> String:
	return "   ·   ".join(Value.descriptions(bindings()))


func validate() -> PackedStringArray:
	var errors := SkillTypeRegistry.validate(self)
	if energy_cost_parameter.base < 0 or adrenaline_cost_parameter.base < 0:
		errors.append("costs must be nonnegative")
	for value in [cooldown, aftercast, cast_time, weapon_speed]:
		if not is_finite(value) or value < 0:
			errors.append("timing must be finite and nonnegative")
	if timing == Timing.WEAPON and weapon_speed <= 0:
		errors.append("weapon_speed must be positive")
	for binding in scalable_values():
		var formula := binding.parameter.formula
		if formula and not formula.valid(false,true): errors.append("Action formulas require caster values")
	if cast_time_parameter.formula and timing != Timing.CAST: errors.append("Cast formula requires cast timing")
	if timing == Timing.CAST and cast_time <= 0 and not cast_time_parameter.formula:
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
		if not effect is ApplyStatusEffect: continue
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
		for formula in effect.formulas():
			if not formula.valid(event_allowed): errors.append("Invalid effect formula")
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

## Payloads are prepared and inspected, but never become direct skill effects
## or contribute action tags and activation requirements.
func all_effects(include_reactions := false) -> Array[SkillEffect]:
	return collect_effects(effects,include_reactions)

static func collect_effects(roots: Array[SkillEffect], include_reactions := false) -> Array[SkillEffect]:
	var result: Array[SkillEffect] = []
	var pending: Array[SkillEffect] = roots.duplicate()
	# Keep preview binding indices stable by visiting all direct effects first.
	var payloads: Array[SkillEffect] = []
	while not pending.is_empty() or not payloads.is_empty():
		if pending.is_empty():
			pending = payloads
			payloads = []
		var effect: SkillEffect = pending.pop_front()
		if effect == null or effect in result: continue
		result.append(effect)
		pending.append_array(effect.children())
		if include_reactions and effect is ApplyStatusEffect and effect.status:
			for rule in effect.status.reactions:
				if rule: payloads.append_array(rule.effects)
	return result

func find_effect(identity: StringName) -> SkillEffect:
	if identity.is_empty(): return null
	for effect in all_effects():
		if effect.key == identity: return effect
	return null


func bindings() -> Array[Value]:
	var values := scalable_values()
	for effect in all_effects(true): values.append_array(effect.scalable_values())
	return values

func all_scalings() -> Array[AttributeScaling]:
	var result := Value.rules(scalable_values())
	for effect in all_effects(true):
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
