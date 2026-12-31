extends AICondition

@export var enemy_status: StatusDefinition
@export var ally_category := StatusDefinition.Category.CURSE
@export var injured_count := 2
@export var threshold := 0.6

func matches(actor: CombatantState, _target: CombatantState, state: BattleState) -> bool:
	var injured := 0
	for unit in state.units:
		if unit.health <= 0: continue
		if enemy_status:
			if unit.hostile != actor.hostile and unit.has_status(enemy_status.id): return true
		elif unit.hostile == actor.hostile:
			if unit.status_index.has_category(ally_category): return true
			if unit.health_ratio() <= threshold:
				injured += 1
				if injured >= injured_count: return true
	return false

func referenced_statuses() -> Array[StatusDefinition]:
	var refs: Array[StatusDefinition] = []
	if enemy_status: refs.append(enemy_status)
	return refs

func describe() -> String:
	if enemy_status: return "Enemy has " + enemy_status.title
	return "Ally has %s or %d allies at or below %d%% HP" % [StatusDefinition.Category.keys()[ally_category].capitalize(),injured_count,threshold*100]
