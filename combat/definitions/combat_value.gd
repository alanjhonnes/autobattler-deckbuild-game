@tool
class_name CombatValue
extends Resource

enum Field { HP, MAX_HP, MISSING_HP, HP_RATIO, ENERGY, ADRENALINE, ARMOR, STACKS, DISTINCT_AILMENTS, SHORTEST, LONGEST, ENERGY_PAID, ADRENALINE_PAID, EVENT_AMOUNT, QUERY, CONSUMED_COUNT }
@export var query: StatusQuery
@export var measure := StatusQuery.Measure.COUNT
@export var field := Field.HP
@export var caster := false
## Explicit subjects are only available inside trigger conditions.
@export_enum("Default:-1","Owner:0","Event actor:1","Event target:2","Status source:3","Original target:4") var subject := -1
@export var status: StatusDefinition

func valid(action_allowed: bool, event_allowed: bool, roles_allowed := false) -> bool:
	if subject != -1 and (not roles_allowed or subject not in TriggeredReaction.Role.values() or (field >= Field.ENERGY_PAID and field != Field.QUERY)): return false
	if field == Field.QUERY: return query and query.valid() and measure in StatusQuery.Measure.values()
	if field == Field.CONSUMED_COUNT: return action_allowed
	if field not in Field.values(): return false
	if field in [Field.STACKS,Field.SHORTEST,Field.LONGEST] and not status: return false
	if field in [Field.ENERGY_PAID,Field.ADRENALINE_PAID]: return action_allowed
	return field != Field.EVENT_AMOUNT or event_allowed

func read(actor: CombatantState, target: CombatantState, ctx: EffectContext = null) -> float:
	# Consumption happens after a strike snapshot and is scoped to this branch.
	if field == Field.CONSUMED_COUNT: return ctx.consumed_count if ctx else 0
	if ctx and ctx.strike_values.has(self): return ctx.strike_values[self]
	var unit := actor if caster else target
	match field:
		Field.QUERY: return query.read(ctx.actor() if ctx else actor,unit,measure)
		Field.HP: return unit.health
		Field.MAX_HP: return unit.max_health
		Field.MISSING_HP: return unit.max_health - unit.health
		Field.HP_RATIO: return unit.health_ratio()
		Field.ENERGY: return unit.energy
		Field.ADRENALINE: return unit.adrenaline
		Field.ARMOR: return unit.stats.get_value(CombatStat.Type.ARMOR)
		Field.ENERGY_PAID: return ctx.action.energy_paid if ctx and ctx.action else 0
		Field.ADRENALINE_PAID: return ctx.action.adrenaline_paid if ctx and ctx.action else 0
		Field.EVENT_AMOUNT: return ctx.event_amount if ctx else 0
		Field.DISTINCT_AILMENTS: return unit.status_index.ailments
		Field.STACKS: return unit.status_index.count(status.id)
	return float(unit.status_index.duration(status.id,field == Field.SHORTEST)) / BattleState.HZ

func referenced_status() -> StatusDefinition:
	return query.status if field == Field.QUERY and query else status

func describe() -> String:
	if field == Field.QUERY:
		return ("caster " if caster else "target ") + query.describe() + " " + StatusQuery.Measure.keys()[measure].to_lower().replace("_"," ")
	if field >= Field.ENERGY_PAID: return String(Field.keys()[field]).to_lower().replace("_"," ")
	var name := "caster " if caster else "target "
	if subject >= 0: name = ["owner ","event actor ","event target ","status source ","original target "][subject]
	if status: name += status.title + " "
	return name + String(Field.keys()[field]).to_lower().replace("_"," ")
