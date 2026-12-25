extends RefCounted

const World = preload("res://expedition/world.gd")
const Party = preload("res://expedition/party.gd")
const ESCORT = preload("res://content/units/escort.tres")
const WARDEN = preload("res://content/units/warden.tres")
const BURROWER = preload("res://content/units/burrower.tres")
const GUARD = preload("res://content/units/guard.tres")
const THEMES := [["venom_dart","heal","purify"],["fireball","flame_lance","heavy_blow"],["arcane_barrier","silence","withering_hex"]]
const NAMES := [["Briar","Adder","Herbalist"],["Cinder","Scorch","Firebrand"],["Specter","Binder","Archivist"]]

static func make(world: World, party: Party, id: int, threat: int) -> EncounterDefinition:
	var site := world.sites[id]
	var region: int = site.region
	var final := id == world.boss
	var guardian: bool = not final and site.kind == "Boss"
	var elite: bool = site.kind == "Elite"
	var tier := world.tier(threat)
	var corrupt := world.corrupted(id,threat)
	var rng := world.stream("enemies/%d" % id)
	var fight := EncounterDefinition.new()
	fight.id = StringName("atlas_%d" % id)
	fight.title = world.title(id) if final or guardian else ["Briar Trail","Cinder Road","Broken Spire"][region]
	fight.enemy_level = 1 + tier + int(elite) + 2*int(guardian) + 3*int(final)
	party.deploy(fight)
	var power := (1.0 + 0.14*tier + 0.09*world.difficulty)
	var count := 3 if final else 2 if guardian or elite else 1
	var opening: bool = site.pos.length() > 20 and not (guardian or elite)
	if not opening and count == 1 and rng.randf() < 0.55:
		count += 1
	for i in count:
		var leader := i == 0 and (guardian or final)
		var base: CombatantDefinition = WARDEN if leader else (BURROWER if region == 0 else ESCORT)
		if opening:
			base = GUARD
		# Keep external .tres skills isolated when a preview scales their effects.
		var unit := base.duplicate_deep(Resource.DEEP_DUPLICATE_ALL) as CombatantDefinition
		var school := i if final else region
		var role := rng.randi_range(0,1) if not leader else 0
		unit.title = ("The Heart" if final else fight.title) if leader else NAMES[school][role]
		var scale := power * (1.25 if corrupt else 1.0)
		if guardian and 3 in world.mods:
			scale *= 1.3
		if not opening:
			var spell: SkillRule = party.skills[THEMES[school][role]]
			unit.priorities.append(spell.duplicate_deep(Resource.DEEP_DUPLICATE_ALL))
			if leader:
				unit.priorities.append(party.skills[THEMES[school][1]].duplicate_deep(Resource.DEEP_DUPLICATE_ALL))
		if corrupt:
			unit.attack_speed *= 1.15
		var hp := 50 if opening else 105 if not elite else 135
		if leader:
			hp = 440 if final else 310
		unit.max_health = roundi(hp * scale * (1.0 + 0.09*tier))
		unit.attack = maxi(1,roundi(base.attack*scale))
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

static func scout(fight: EncounterDefinition) -> String:
	var lines := PackedStringArray()
	for unit in fight.enemies:
		lines.append("%s   ·   %d HP" % [unit.title,unit.max_health])
		var spells: Array[SkillDefinition] = [unit.basic_attack]
		for rule in unit.priorities:
			spells.append(rule.skill)
		for spell in spells:
			var cues := PackedStringArray()
			for effect in spell.all_effects():
				if effect.children().is_empty():
					var detail := "%d damage" % unit.attack if effect is DamageEffect and effect.use_attack else effect.describe()
					if detail:
						cues.append(detail)
			lines.append("    %s  ·  %.2fs  ·  %s" % [spell.title,spell.duration(unit)," · ".join(cues)])
	return "\n".join(lines)
