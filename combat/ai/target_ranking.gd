class_name TargetRanking
extends Resource
enum Kind { FOCUS, LOWEST_HEALTH }
@export var kind := Kind.FOCUS
func score(actor: CombatantState, target: CombatantState, state: BattleState) -> float:
	match kind:
		Kind.LOWEST_HEALTH: return -target.health_ratio()
		_: return 1.0 if not actor.hostile and actor.hostile != target.hostile and target.id == state.focus_id else 0.0
