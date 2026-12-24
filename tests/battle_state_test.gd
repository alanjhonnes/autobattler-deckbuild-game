extends RefCounted


func run(t) -> bool:
	var first: CombatantState = t.battle().state.units[0]
	var other: CombatantState = t.battle().state.units[0]
	t.check(first.definition == other.definition, "shared definition")
	first.health -= 10
	first.apply_status(StatusDefinition.flag(&"Mark"), first.id)
	first.loadout.get_slot(0).start_cooldown()
	t.check(other.health == other.definition.max_health and other.statuses.is_empty(), "battle isolation")
	t.check(other.loadout.get_slot(0).is_ready(), "independent cooldowns")
	t.check(other.energy == other.definition.max_energy and other.adrenaline == 0, "initial pools")
	other.energy -= 1.0
	other.advance()
	t.check(other.energy > other.definition.max_energy - 1, "regen")
	for i in 90:
		other.advance()
	t.check(other.energy == other.definition.max_energy, "capped regen")
	return true
