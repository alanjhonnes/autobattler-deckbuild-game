extends RefCounted

const World = preload("res://expedition/world.gd")
const Party = preload("res://expedition/party.gd")
const ESCORT = preload("res://content/units/escort.tres")
const WARDEN = preload("res://content/units/warden.tres")
const BURROWER = preload("res://content/units/burrower.tres")
const GUARD = preload("res://content/units/guard.tres")
const THEMES := [["venom_dart","heal","purify"],["fireball","flame_lance","heavy_blow"],["arcane_barrier","silence","withering_hex"]]
const NAMES := [["Briar","Adder","Herbalist"],["Cinder","Scorch","Firebrand"],["Specter","Binder","Archivist"]]
const APPROACH_POWER := [0.45, 0.66, 0.82, 0.93]
const APPROACH_TITLES := ["Scouts","Reinforcements","Vanguard","Retinue"]

static func route(world: World, party: Party, id: int, threat: int, identity: String, legacy_finale := false) -> Array[EncounterDefinition]:
	var kind: String = world.sites[id].kind
	var finale := make(world,party,id,threat,-1,legacy_finale)
	finale.id = StringName(identity)
	var count := 4 if kind == "Boss" else 3 if kind == "Elite" else 2
	var fights: Array[EncounterDefinition] = []
	for wave in count:
		var fight := make(world,party,id,threat,wave)
		fight.id = StringName("%s/%d" % [identity,wave+1])
		# Adventure's transition carries persistent resources between fights
		# whose combatants share the same definitions and formation.
		fight.party.assign(finale.party)
		fights.append(fight)
	fights.append(finale)
	return fights

static func make(world: World, party: Party, id: int, threat: int, wave := -1, legacy := false) -> EncounterDefinition:
	var site := world.sites[id]
	var region: int = site.region
	var finale := wave == -1
	var final := finale and id == world.boss
	var guardian: bool = finale and not final and site.kind == "Boss"
	var elite: bool = finale and site.kind == "Elite"
	var tier := world.tier(threat)
	var corrupt := world.corrupted(id,threat)
	var rng := world.stream("enemies/%d" % id if finale else "enemies/%d/wave/%d" % [id,wave])
	var fight := EncounterDefinition.new()
	fight.block_seed = "%d/%d" % [world.world_seed, id]
	fight.id = StringName("atlas_%d" % id)
	fight.title = world.title(id) if final or guardian else ["Briar Trail","Cinder Road","Broken Spire"][region]
	fight.enemy_level = 1 + tier + int(elite) + 2*int(guardian) + 3*int(final)
	if finale:
		party.deploy(fight)
	else:
		fight.loadout = party.setup.policy
		fight.block_seed += "/%d" % wave
		fight.title = APPROACH_TITLES[wave]
		fight.enemy_level = maxi(1,tier+wave)
	var power := (1.0 + 0.14*tier + 0.09*world.difficulty)
	var count := 3 if final else 2 if guardian or elite else 1
	var opening: bool = site.pos.length() > 20 and site.kind == "Battle"
	if not opening and count == 1 and rng.randf() < 0.55:
		count += 1
	if not finale:
		power *= APPROACH_POWER[wave]
		count = 2 if wave >= 2 else 1
	for i in count:
		var leader := i == 0 and (guardian or final)
		var elite_leader := i == 0 and elite and not legacy
		var base: CombatantDefinition = WARDEN if leader else (BURROWER if region == 0 else ESCORT)
		if opening:
			base = GUARD
		# Keep external .tres skills isolated when a preview scales their effects.
		var unit := base.duplicate_deep(Resource.DEEP_DUPLICATE_ALL) as CombatantDefinition
		var school := i if final else region
		var role := rng.randi_range(0,1) if not leader else 0
		unit.title = ("The Heart" if final else fight.title) if leader else NAMES[school][role]
		if elite_leader:
			unit.title += " Elite"
			fight.title = unit.title
		var scale := power * (1.25 if corrupt else 1.0)
		if guardian and 3 in world.mods:
			scale *= 1.3
		if not opening and (finale or wave > 0):
			var spell: SkillRule = party.skills[THEMES[school][role]]
			unit.priorities.append(spell.duplicate_deep(Resource.DEEP_DUPLICATE_ALL))
			if leader:
				unit.priorities.append(party.skills[THEMES[school][1]].duplicate_deep(Resource.DEEP_DUPLICATE_ALL))
			elif elite_leader:
				unit.priorities.append(party.skills[THEMES[school][1-role]].duplicate_deep(Resource.DEEP_DUPLICATE_ALL))
		if corrupt:
			unit.attack_speed *= 1.15
		var hp := 50 if opening else 105 if not elite else 135
		if elite and not legacy:
			hp += 15 if elite_leader else -15
		if leader:
			hp = 440 if final else 310
		unit.max_health = roundi(hp * scale * (1.0 + 0.09*tier))
		if party.setup.level <= 3:
			unit.max_health *= 2
		unit.weapon.attack_damage = maxi(1, roundi(base.attack * scale * (0.65 if leader else 1.0)))
		var skills := [unit.basic_attack]
		for rule in unit.priorities:
			skills.append(rule.skill)
		var scaled := {}
		for skill in skills:
			for effect in skill.all_effects():
				if not scaled.has(effect):
					effect.scale_enemy(scale * (0.65 if leader else 0.75))
					scaled[effect] = true
		fight.enemies.append(unit)
	return fight

static func arena(world: World, id: int) -> String:
	return "ashlands" if id == world.boss else ["forest","ashlands","ruins"][world.sites[id].region]

static func scout(fight: EncounterDefinition, include_stats := true) -> String:
	var lines := PackedStringArray()
	for unit in fight.enemies:
		var stats := CombatantState.Stats.new(unit)
		if include_stats:
			lines.append("%s   ·   %d HP" % [unit.title,stats.max_health])
		lines.append(scout_skills(unit,stats))
	return "\n".join(lines)

static func scout_skills(unit: CombatantDefinition, stats: CombatantState.Stats) -> String:
	var lines := PackedStringArray()
	var spells: Array[SkillDefinition] = [unit.basic_attack]
	for rule in unit.priorities:
		spells.append(rule.skill)
	for spell in spells:
		var cues := PackedStringArray()
		for effect in spell.all_effects():
			if effect.children().is_empty():
				var detail := "%d damage" % effect.damage_for(stats.attack_value()) if effect is DamageEffect and effect.uses_weapon() else effect.describe()
				if detail:
					cues.append(detail)
		lines.append("    %s  ·  %.2fs  ·  %s" % [spell.title,stats.activation_time(spell)," · ".join(cues)])
	return "\n".join(lines)
