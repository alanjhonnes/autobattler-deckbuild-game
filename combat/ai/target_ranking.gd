@tool
class_name TargetRanking
extends Resource
enum Kind { FOCUS, LOWEST_HEALTH, MISSING_STATUS, HIGHEST_QUERY, LOWEST_QUERY, FASTEST_WEAPON }
@export var query: StatusQuery
@export var measure := StatusQuery.Measure.COUNT
@export var kind := Kind.FOCUS
@export var status: StatusDefinition

func query_label() -> String:
	var direction := "highest" if kind == Kind.HIGHEST_QUERY else "lowest"
	var metric: String = StatusQuery.Measure.keys()[measure].to_lower().replace("_"," ")
	return "%s %s %s" % [direction,query.describe(),metric]

func score(actor: CombatantState, target: CombatantState, state: BattleState) -> float:
	match kind:
		Kind.FASTEST_WEAPON: return -target.stats.weapon_time()
		Kind.HIGHEST_QUERY: return query.read(actor,target,measure)
		Kind.LOWEST_QUERY: return -query.read(actor,target,measure)
		Kind.MISSING_STATUS: return 1.0 if status and not target.has_status(status.id) else 0.0
		Kind.LOWEST_HEALTH: return -target.health_ratio()
		_: return 1.0 if not actor.hostile and actor.hostile != target.hostile and target.id == state.focus_id else 0.0
