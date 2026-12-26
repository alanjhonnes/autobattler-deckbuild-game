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
	var expected := {
		"Warrior": [90, 2, 53], "Paladin": [100, 2, 50], "Ranger": [70, 3, 59],
		"Cleric": [50, 4, 67], "Sorcerer": [50, 4, 67], "Warlock": [50, 4, 67],
	}
	var templates := preload("res://content/catalog.tres").playable()
	for hero in expected:
		var unit := CombatantState.new(templates[hero], 0, false)
		unit.energy = 0
		for tick in BattleState.HZ:
			unit.advance()
		t.check(is_equal_approx(unit.energy, expected[hero][1]), hero + " energy per second")
		var incoming := EffectContext.new(0, first, unit, first.definition.basic_attack, [])
		var hit := incoming.hit(75, 25, &"")
		t.check(unit.definition.armor == expected[hero][0] and hit.amount == expected[hero][2], hero + " armor on combined hit")
	return true
