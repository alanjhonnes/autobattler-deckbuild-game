extends RefCounted

const Setup = preload("res://party/party_setup.gd")
const Run = preload("res://party/adventure.gd")
const FROST = preload("res://tests/fixtures/frostfang.tres")
const FROST_STATUS = preload("res://tests/fixtures/frostbite.tres")
const SPEAR = preload("res://tests/fixtures/training_spear.tres")
const SENTRY = preload("res://tests/fixtures/sentry.tres")
const ENCOUNTER = preload("res://tests/fixtures/extension_encounter.tres")
const Recovery = preload("res://tests/fixtures/recover_on_hit.gd")

class Counter extends CombatReaction:
	var actions := 0
	var hits := 0
	var buffs := 0
	func react(hook: Hook, _context: EffectContext, _result: Variant) -> void:
		match hook:
			Hook.ACTION_RESOLVED: actions += 1
			Hook.HIT_RESOLVED: hits += 1
			Hook.BUFF_APPLIED: buffs += 1

class PreventHit extends CombatReaction:
	func react(hook: Hook, _context: EffectContext, result: Variant) -> void:
		if hook == Hook.HIT_ATTEMPT: result.landed = false

func run(t) -> bool:
	var catalog := Setup.CATALOG.duplicate() as ContentCatalog
	t.check(catalog.validate().is_empty(), "all shipped Resources validate")
	catalog.weapons.append(SPEAR)
	catalog.statuses.append(FROST_STATUS)
	catalog.skills.append(FROST)
	catalog.units.append(SENTRY)
	catalog.encounters.append(ENCOUNTER)
	var preset := SkillRule.new()
	preset.skill = FROST
	catalog.reserve.append(preset)
	t.check(catalog.validate().is_empty(), "new enemy, weapon, skill and status register through data")
	_validate_errors(t, catalog)
	_identity(t, catalog)
	_scaling(t)
	_statuses_and_hits(t)
	_hooks(t)
	_targeting(t)
	return true

func _validate_errors(t, catalog: ContentCatalog) -> void:
	var duplicate := FROST.duplicate() as SkillDefinition
	catalog.skills.append(duplicate)
	t.check("\n".join(catalog.validate()).contains("duplicate id"), "duplicate definition IDs report diagnostics")
	catalog.skills.pop_back()
	var invalid := FROST.duplicate(true) as SkillDefinition
	invalid.id = &"invalid"
	invalid.cooldown = NAN
	t.check("\n".join(invalid.validate()).contains("timing"), "nonfinite timing rejected")
	invalid = FROST.duplicate(true)
	invalid.find_effect(&"impact").amount_parameter.scaling.weights[&"Strength"] = NAN
	t.check("\n".join(invalid.validate()).contains("scaling"), "invalid parameter scaling rejected")
	var reference := ScoutingParameter.new()
	reference.skill = FROST
	reference.token = &"charge"
	reference.effect_key = &"missing"
	t.check(not reference.validate().is_empty(), "unresolved scouting references rejected")
	reference.effect_key = &"impact"
	t.check(reference.validate().is_empty() and reference.evaluate(2) == 14, "scouting resolves an explicit effect parameter")
	var absent := FROST.duplicate() as SkillDefinition
	absent.id = &"unregistered_reference"
	absent.weapon = WeaponDefinition.new()
	catalog.skills.append(absent)
	t.check("\n".join(catalog.validate()).contains("weapon not registered"), "missing catalog references rejected")
	catalog.skills.pop_back()

func _identity(t, catalog: ContentCatalog) -> void:
	var encounter := ENCOUNTER.duplicate() as EncounterDefinition
	var hero := encounter.party[0].duplicate() as CombatantDefinition
	hero.title = "A renamed hero"
	hero.primary = hero.primary.duplicate()
	hero.primary.title = "A renamed profession"
	encounter.party = [hero, hero]
	var setup := Setup.new(encounter, catalog)
	t.check(setup.formation == ["Warrior", "Warrior#2"], "hero instances distinguish a repeated definition")
	t.check(setup.hero_name("Warrior#2") == "A renamed hero 2", "display names never expose instance keys")
	t.check(setup.owner(&"execute") == "Warrior" and setup.owner(&"execute#2") == "Warrior#2", "acquired copies have independent ownership")
	setup.toggle_manual(&"execute#2")
	var saved = JSON.parse_string(JSON.stringify(setup.serialize()))
	var restored := Setup.new(encounter, catalog)
	t.check(restored.restore(saved) and restored.reserved == [&"execute#2"], "new save restores copy-specific reservations after renames")
	t.check(restored.set_secondary("Warrior", "Ranger"), "profession IDs survive display-name changes")
	var extra := restored.acquire(restored.rules[&"execute"])
	t.check(restored.equip("Warrior", extra), "a second copy can occupy an independent binding")
	var snapshot := restored.snapshot()
	t.check(snapshot.party[0].instance_id != snapshot.party[1].instance_id, "snapshot carries hero instance identity")
	var authored := CombatantState.new(t.ENCOUNTER.party[1], 0, false)
	t.check(authored.loadout.slots[0].binding_id != authored.loadout.slots[1].binding_id and authored.loadout.slots[1].binding_id != authored.loadout.slots.back().binding_id, "standalone authored bindings and basic attack have distinct keys")
	var unit := CombatantState.new(snapshot.party[0], 0, false)
	unit.loadout.slots[0].start_cooldown()
	t.check(unit.loadout.slots[0].binding_id != unit.loadout.slots[1].binding_id and unit.loadout.slots[1].is_ready(), "copies have independent cooldown identity")
	t.check(restored.equip("Warrior", &"fixture_frostfang"), "fixture skill enters the existing loadout flow")
	var run_state := Run.new(restored)
	var again := Run.new(restored)
	t.check(again.restore(JSON.parse_string(JSON.stringify(run_state.serialize()))), "fixture content survives a new-schema checkpoint")
	var state := BattleState.new(run_state.current())
	state.units[0].loadout.slots[0].remaining = 17
	state.units[0].loadout.slots[1].remaining = 29
	state.outcome = "Victory"
	run_state.resolve(0, state)
	t.check(again.restore(JSON.parse_string(JSON.stringify(run_state.serialize()))), "completed checkpoint restores repeated-copy resources")
	var carried := BattleState.new(again.current())
	again.apply_resources(carried)
	t.check(carried.units[0].loadout.slots[0].remaining == 17 and carried.units[0].loadout.slots[1].remaining == 29, "cooldown carry uses copy identity rather than definition identity")
	var before := restored.serialize()
	var corrupt := before.duplicate(true)
	corrupt.encounter = "unknown"
	t.check(not restored.restore(corrupt) and restored.serialize() == before, "unknown encounter is rejected atomically")
	corrupt = before.duplicate(true)
	corrupt.version = 1
	t.check(not restored.restore(corrupt) and restored.serialize() == before, "old save format is rejected atomically")
	var profession := hero.primary.duplicate() as ProfessionDefinition
	profession.weapons = profession.weapons.duplicate()
	profession.weapons.append(SPEAR)
	var build := Setup.Build.new(profession, catalog.professions)
	t.check(build.equip_weapon(SPEAR.id) and build.configure(hero).equipment == SPEAR, "additional independent weapon needs only data")
	var policy := LoadoutPolicy.new()
	policy.active_slots = 8
	t.check(policy.accepts(8) and not policy.accepts(9), "alternative loadout limits use the same contract")

func _scaling(t) -> void:
	var skill := FROST.duplicate(true) as SkillDefinition
	skill.effects.append(HealEffect.new())
	skill.effects.reverse()
	skill.tune({"Strength": 10})
	t.check(skill.find_effect(&"impact").amount == 14 and FROST.find_effect(&"impact").amount == 7, "reordering effects preserves scaling ownership and authored data")
	var shared := DamageEffect.new()
	shared.amount = 10
	shared.amount_parameter.scaling = AttributeScaling.new()
	shared.amount_parameter.scaling.weights = {&"Strength": 1.0}
	var first := HitEffect.new()
	first.hit = shared
	var second := HitEffect.new()
	second.hit = shared
	skill = SkillDefinition.new()
	skill.effects = [first, second]
	skill.tune({"Strength": 10})
	t.check(shared.amount == 20, "a shared nested parameter scales once")
	var base := preload("res://content/units/warden.tres").duplicate() as CombatantDefinition
	var other := SkillDefinition.new()
	other.effects = [shared]
	var rule := SkillRule.new()
	rule.skill = other
	base.basic_attack = skill
	base.priorities = [rule]
	var scaled := Setup.TABLE.enemy(base, 5)
	t.check(scaled.basic_attack.effects[0].hit.amount == roundi(20 * Setup.TABLE.damage_factor(5)), "shared effects across enemy skills scale once")

func _statuses_and_hits(t) -> void:
	var sim: BattleSimulation = t.duel(FROST)
	var actor := sim.state.units[0]
	var target := sim.state.units[1]
	t.check(sim.start(actor, actor.loadout.slots[0], target), "fixture skill executes in the shipping simulator")
	sim.advance(0.5)
	t.check(target.health == 143 and target.has_status(FROST_STATUS.id), "composite fixture applies its hit and new status")
	t.check(is_equal_approx(target.stats.get_value(CombatStat.Type.ATTACK_SPEED), 0.9), "status owns its stat modifier")
	var context := EffectContext.new(sim.state.tick, actor, target, FROST, sim.events)
	context.poison(3, 2)
	context.cleanse(1)
	t.check(target.has_status(FROST_STATUS.id) and not target.has_status(&"Poison"), "newest eligible status removed across definitions")
	sim.advance(1)
	t.check(target.health == 141, "fixture status ticks through the generic lifecycle")
	context.cleanse(1)
	t.check(not target.has_status(FROST_STATUS.id) and target.stats.get_value(CombatStat.Type.ATTACK_SPEED) == 1, "cleanse removes the status modifier")
	var fractional := FROST_STATUS.duplicate() as StatusDefinition
	fractional.duration = 2.5
	sim = t.duel(FROST)
	actor = sim.state.units[0]
	target = sim.state.units[1]
	context = EffectContext.new(0, actor, target, FROST, sim.events)
	context.apply_status(fractional, 2)
	sim.advance(0.5)
	t.check(target.health == 150, "fractional-duration status does not tick early")
	sim.advance(0.5)
	t.check(target.health == 148, "periodic interval starts at application")
	sim.advance(1.5)
	t.check(target.health == 146 and target.statuses.is_empty(), "fractional-duration status expires without a partial extra tick")
	var attack := FROST.duplicate(true) as SkillDefinition
	attack.timing = SkillDefinition.Timing.INSTANT
	attack.effects[0].on_hit.append(Recovery.new())
	sim = t.duel(attack)
	actor = sim.state.units[0]
	target = sim.state.units[1]
	actor.health -= 10
	target.reactions.append(PreventHit.new())
	sim.start(actor, actor.loadout.slots[0], target)
	t.check(target.health == 150 and target.statuses.is_empty() and actor.health == 140, "prevented hit skips damage, linked ailment and caster recovery")
	sim = t.duel(attack)
	actor = sim.state.units[0]
	target = sim.state.units[1]
	actor.health -= 10
	sim.start(actor, actor.loadout.slots[0], target)
	t.check(target.health == 143 and target.has_status(FROST_STATUS.id) and actor.health == 145, "a new effect module executes without changing central dispatch")
	t.check(attack.effects[0].on_hit.back().describe().contains("Recover"), "a new module supplies its own description")
	var event: BattleEvent = sim.events[0]
	t.check(event.skill_id == attack.id and event.skill == attack.title, "events retain stable identity and captured display text")

func _hooks(t) -> void:
	var encounter := ENCOUNTER.duplicate() as EncounterDefinition
	encounter.enemies = [SENTRY, SENTRY]
	var skill := FROST.duplicate(true) as SkillDefinition
	skill.timing = SkillDefinition.Timing.INSTANT
	skill.targeting = TargetSelector.new()
	skill.targeting.pattern = TargetSelector.Pattern.ALL
	var hero := encounter.party[0].duplicate() as CombatantDefinition
	hero.priorities = []
	hero.basic_attack = skill
	encounter.party = [hero]
	var sim := BattleSimulation.new(encounter, t.Passive.new())
	var counter := Counter.new()
	sim.state.units[0].reactions.append(counter)
	sim.start(sim.state.units[0], sim.state.units[0].loadout.slots[0], sim.state.units[1])
	t.check(counter.actions == 1 and counter.hits == 2, "multi-target reactions distinguish actions and individual hits")
	var buff := ApplyStatusEffect.new()
	buff.status = StatusDefinition.flag(&"fixture_buff")
	buff.status.category = StatusDefinition.Category.BUFF
	skill = SkillDefinition.new()
	skill.timing = SkillDefinition.Timing.INSTANT
	skill.targeting.pattern = TargetSelector.Pattern.ALL
	skill.targets_ally = true
	skill.effects = [buff]
	hero.basic_attack = skill
	encounter.party = [hero, hero, hero]
	sim = BattleSimulation.new(encounter, t.Passive.new())
	counter = Counter.new()
	sim.state.units[0].reactions.append(counter)
	sim.start(sim.state.units[0], sim.state.units[0].loadout.slots[0], sim.state.units[0])
	t.check(counter.actions == 1 and counter.buffs == 3, "successful buff hooks fire once per recipient")
	var context := EffectContext.new(0, sim.state.units[0], sim.state.units[1], skill, sim.events)
	buff.resolve(context)
	t.check(counter.buffs == 3, "failed unique reapplication does not emit a successful buff hook")
	skill = FROST.duplicate(true)
	sim = t.duel(skill)
	counter = Counter.new()
	sim.state.units[0].reactions.append(counter)
	sim.start(sim.state.units[0], sim.state.units[0].loadout.slots[0], sim.state.units[1])
	context = EffectContext.new(0, sim.state.units[1], sim.state.units[0], skill, sim.events)
	context.interrupt()
	sim.advance(1)
	t.check(counter.actions == 0 and counter.hits == 0, "interruption emits no resolution reaction")

func _targeting(t) -> void:
	var sim: BattleSimulation = t.battle()
	var skill: SkillDefinition = sim.state.units[0].loadout.slots[0].definition.duplicate()
	skill.targeting = TargetSelector.new()
	skill.targeting.pattern = TargetSelector.Pattern.REAR
	var actor := sim.state.units[0]
	var target := sim.state.units[3]
	t.check(not skill.targeting.rejection(actor, target, false).is_empty(), "rear target legality uses the same selector as collection")
	target.rear = true
	var recipients := skill.targeting.collect(sim.state, actor, target, false)
	t.check(recipients == [target.id], "selector collects stable battle IDs")
