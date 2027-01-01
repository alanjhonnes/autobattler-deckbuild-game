@tool
extends RefCounted

## Named child slots keep order and execution context visible to both forms
## and diagnostics. These are authoring hints, never a second resolver.
enum Context { INHERIT, HIT, PRODUCER }
var field: StringName
var label: String
var many: bool
var context: Context

func _init(property: StringName, title: String, multiple := true, input := Context.INHERIT) -> void:
	field = property
	label = title
	many = multiple
	context = input

static func for_owner(owner: Resource) -> Array:
	if owner is SkillDefinition: return [new(&"effects", "Per primary recipient")]
	if owner is HitEffect:
		return [new(&"hit", "Damage producer", false, Context.PRODUCER),
			new(&"on_hit", "Landed hit on surviving target", true, Context.HIT),
			new(&"on_damage_self", "HP lost, recover on caster", true, Context.HIT)]
	if owner is MultiHitEffect: return [new(&"strike", "Repeated strike", false)]
	if owner is ConditionalEffect: return [new(&"effects", "Condition passed")]
	if owner is TargetedEffect: return [new(&"effects", "Per secondary recipient")]
	if owner is InterruptActivationEffect: return [new(&"on_interrupt", "Successful interrupt")]
	if owner is AilmentOperationEffect and owner.operation == AilmentOperationEffect.Operation.CONVERT:
		return [new(&"destination", "Replacement ailment", false)]
	if owner is StatusDefinition: return [new(&"reactions", "Reactions")]
	if owner is TriggeredReaction: return [new(&"effects", "Event payload")]
	if owner is SkillVisual:
		return [new(&"casting", "Casting", false), new(&"projectile", "Flight", false),
			new(&"impact", "Impact", false), new(&"persistent", "Persistent", false),
			new(&"cues", "Event cues")]
	if owner is VisualPhase: return [new(&"components", "Components")]
	if owner is SkillRule: return [new(&"conditions", "Automatic use"), new(&"rankings", "Target preferences")]
	return []

func accepts(owner: Resource, child: Resource) -> bool:
	match field:
		&"hit": return child is SkillEffect and child.produces_hit()
		&"strike": return child is DamageEffect or child is HitEffect
		&"destination": return child is ApplyStatusEffect
		&"reactions": return child is TriggeredReaction
		&"conditions": return child is AICondition
		&"rankings": return child is TargetRanking
		&"projectile": return child is ProjectileProfile
		&"casting", &"impact", &"persistent": return child is VisualPhase and not child is ProjectileProfile
		&"cues": return child is SkillVisual.Cue
		&"components":
			if child is TrailEffect or child is ProjectileBodyEffect: return owner is ProjectileProfile
			return child is VisualComponent
	return child is SkillEffect
