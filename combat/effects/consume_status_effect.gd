@tool
class_name ConsumeStatusEffect
extends SkillEffect

enum Order { NEWEST, OLDEST, SHORTEST }
@export var query: StatusQuery
## A reaction can spend its own instance without a circular resource reference.
@export var triggering_only := false
@export var caster := false
@export var order := Order.NEWEST
@export var distinct := false
## Zero consumes all matches. Minimum zero allows activation without matches.
@export var count := 1
@export var minimum := 1

func _select(actor: CombatantState, target: CombatantState) -> Array[StatusInstance]:
	var holder := actor if caster else target
	var matches: Array[StatusInstance] = []
	for stack in holder.statuses:
		if query.matches(stack,actor): matches.append(stack)
	if order == Order.NEWEST: matches.reverse()
	elif order == Order.SHORTEST: matches.sort_custom(_shorter)
	var selected: Array[StatusInstance] = []
	var seen := {}
	for stack in matches:
		if distinct and seen.has(stack.definition.id): continue
		seen[stack.definition.id] = true
		selected.append(stack)
		if selected.size() == count: break
	return selected

func _shorter(a: StatusInstance, b: StatusInstance) -> bool:
	if a.timed != b.timed: return a.timed
	if a.remaining != b.remaining: return a.remaining < b.remaining
	return a.order < b.order

func rejection_for(actor: CombatantState, target: CombatantState) -> String:
	if triggering_only: return "Requires a status reaction"
	if minimum and _select(actor,target).size() < minimum:
		return "Requires %d matching %s" % [minimum,query.describe()]
	return ""

func resolve(ctx: EffectContext) -> void:
	ctx.consumed_count = 0
	if triggering_only:
		if ctx.trigger_status and ctx.target().status_index.contains(ctx.trigger_status):
			ctx.consumed_count = 1
			ctx.spend_stack(ctx.trigger_status)
		return
	var selected := _select(ctx.actor(),ctx.target())
	if selected.size() < minimum: return
	var removal := ctx.linked(ctx.trigger_result,caster)
	# Commit the entire selection before any end trigger can change it.
	for stack in selected:
		removal.target().remove_instance(stack,StatusInstance.EndReason.CONSUMED)
	ctx.consumed_count = selected.size()
	for stack in selected:
		removal.status_spent(stack)

func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if not triggering_only and (not query or not query.valid()): errors.append("Invalid consumption query")
	if order not in Order.values() or count < 0 or minimum < 0 or (count > 0 and minimum > count):
		errors.append("Invalid consumption limits")
	return errors

func referenced_statuses() -> Array[StatusDefinition]:
	if query and query.status: return [query.status]
	return []

func links() -> Array[Relationship]:
	if query and query.status: return [Relationship.new(Relation.CONSUMES,query.status)]
	return []

func describe() -> String:
	if triggering_only: return "End this effect"
	return "Consume %s %s%s on %s" % ["up to %d" % count if count else "all","distinct " if distinct else "",query.describe(),"caster" if caster else "target"]
