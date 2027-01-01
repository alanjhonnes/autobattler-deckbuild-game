@tool
class_name TargetedEffect
extends SkillEffect

## Runs once per parent recipient. Use a single anchor for a party-wide branch.
enum Selection { CASTER, ORIGINAL, CURRENT_ENEMY, ALL_ALLIES, ALL_ENEMIES, LOWEST_ALLY, OTHER_ENEMY }
@export var selection := Selection.CASTER
@export var exclude_original := false
@export var prefer_caster_on_tie := false
## Compute formula inputs on the original recipient before redirecting the payload.
@export var snapshot_original := false
@export var condition: CombatCondition
@export var optional := false
@export var effects: Array[SkillEffect] = []

func recipients(actor: CombatantState, original: CombatantState) -> Array[CombatantState]:
	var candidates: Array[CombatantState] = []
	match selection:
		Selection.CASTER: candidates.append(actor)
		Selection.ORIGINAL: candidates.append(original)
		Selection.CURRENT_ENEMY:
			if actor.battle: candidates.append(actor.battle.focused_enemy(actor))
		_:
			if actor.battle:
				var allies := selection in [Selection.ALL_ALLIES,Selection.LOWEST_ALLY]
				for id in actor.battle.living(actor.hostile if allies else not actor.hostile):
					candidates.append(actor.battle.unit(id))
	var result: Array[CombatantState] = []
	for unit in candidates:
		if not unit or unit.health <= 0: continue
		if unit == original and (exclude_original or selection == Selection.OTHER_ENEMY): continue
		if condition and not condition.matches(actor,unit): continue
		var eligible := true
		for effect in effects:
			var subject := original if effect is TargetedEffect else unit
			if effect.rejection_for(actor,subject):
				eligible = false
				break
		if not eligible: continue
		if selection == Selection.LOWEST_ALLY and result:
			var ratio := unit.health_ratio()
			var best := result[0].health_ratio()
			if ratio < best or (prefer_caster_on_tie and unit == actor and ratio == best):
				result[0] = unit
		else: result.append(unit)
		if selection == Selection.OTHER_ENEMY: break
	return result

func rejection_for(actor: CombatantState, target: CombatantState) -> String:
	return "" if optional or recipients(actor,target) else "No eligible secondary recipient"

func resolve(ctx: EffectContext) -> void:
	var original := ctx.original_target if ctx.original_target else ctx.target()
	for unit in recipients(ctx.actor(),original):
		if ctx.actor().health <= 0: break
		if unit.health <= 0: continue
		var child := ctx.linked(ctx.trigger_result)
		child.original_target = original
		if snapshot_original:
			child._target = original
			child.snapshot_effects(effects)
		child._target = unit
		child.last_hit = ctx.last_hit
		child.damage = ctx.damage
		for effect in effects:
			if not child.participants_alive(): break
			if effect.can_target(unit): effect.resolve(child)

func children() -> Array[SkillEffect]:
	return effects

func referenced_statuses() -> Array[StatusDefinition]:
	if condition: return condition.statuses()
	return []

func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if selection not in Selection.values() or effects.is_empty(): errors.append("Invalid targeted branch")
	if condition and not condition.valid(): errors.append("Invalid recipient condition")
	return errors

func describe() -> String:
	return preview_text(0,null)

func describe_for(attack: float) -> String:
	return preview_text(attack,null)

func preview_text(attack: float, modifiers: ActionExecutionModifiers) -> String:
	return target_label() + " · " + _payload_text(attack,modifiers)

func target_label() -> String:
	var label: String = Selection.keys()[selection].capitalize()
	if exclude_original: label += " except original"
	if condition: label += " if " + condition.describe()
	return label

func _payload_text(attack: float, modifiers: ActionExecutionModifiers) -> String:
	var parts := PackedStringArray()
	for effect in effects:
		parts.append(effect.preview_text(attack,modifiers) if modifiers else effect.describe_for(attack))
	return " · ".join(parts)
