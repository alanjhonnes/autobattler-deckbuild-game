class_name TargetRanking
extends Resource
enum Kind { FOCUS, LOWEST_HEALTH, MISSING_STATUS }
@export var kind := Kind.FOCUS
@export var status: StatusDefinition

func score(actor: CombatantState, target: CombatantState, state: BattleState) -> float:
	match kind:
		Kind.MISSING_STATUS: return 1.0 if status and not target.has_status(status.id) else 0.0
		Kind.LOWEST_HEALTH: return -target.health_ratio()
		_: return 1.0 if not actor.hostile and actor.hostile != target.hostile and target.id == state.focus_id else 0.0
