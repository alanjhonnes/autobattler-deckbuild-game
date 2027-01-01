@tool
class_name TargetSelector
extends Resource

enum Pattern { SINGLE, REAR, ALL, SELF }
@export var pattern := Pattern.SINGLE

func rejection(actor: CombatantState, target: CombatantState, allies: bool) -> String:
	if allies != (actor.hostile == target.hostile):
		return "Choose an ally" if allies else "Choose an enemy"
	if pattern == Pattern.SELF and actor != target: return "Self only"
	if pattern == Pattern.REAR and not target.rear: return "Choose a rear target"
	return ""

func anchor(actor: CombatantState, state: BattleState, id: int, allies: bool) -> CombatantState:
	match pattern:
		Pattern.SELF: return actor
		Pattern.ALL: return state.first_living(actor.hostile if allies else not actor.hostile)
	return state.units[id] if id >= 0 and id < state.units.size() else null

func collect(state: BattleState, actor: CombatantState, target: CombatantState, allies: bool) -> Array[int]:
	var result: Array[int] = []
	if pattern in [Pattern.SINGLE, Pattern.SELF]:
		result.append(target.id)
	else:
		for candidate in state.units:
			if candidate.health > 0 and rejection(actor, candidate, allies).is_empty():
				result.append(candidate.id)
	return result

func needs_anchor() -> bool:
	return pattern in [Pattern.SINGLE, Pattern.REAR]

func label(allies: bool) -> String:
	match pattern:
		Pattern.REAR: return "Rear"
		Pattern.ALL: return "All allies" if allies else "All foes"
	return ""

func start_detail() -> String:
	return "Rear slots targeted" if pattern == Pattern.REAR else ""

func order_detail(allies: bool) -> String:
	return label(allies) if pattern == Pattern.ALL else ""


func validate() -> PackedStringArray:
	return PackedStringArray(["unknown targeting pattern"]) if pattern < 0 or pattern >= Pattern.size() else PackedStringArray()
