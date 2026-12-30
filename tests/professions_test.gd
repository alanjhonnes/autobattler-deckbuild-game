extends RefCounted

const Setup = preload("res://party/party_setup.gd")
const RAID = preload("res://content/encounters/bombardier.tres")


func test_weapon_damage(t) -> void:
	var sword := preload("res://content/weapons/sword.tres")
	var hammer := preload("res://content/weapons/hammer.tres")
	for profession in Setup.CATALOG.professions:
		var weapon := profession.default_weapon
		if weapon != hammer:
			t.check(weapon.attack_damage < hammer.attack_damage, "hammer hits hardest vs " + weapon.title)
		if weapon != sword:
			t.check(weapon.attack_damage / weapon.attack_time < sword.attack_damage / sword.attack_time, "sword leads DPS vs " + weapon.title)
	var setup := Setup.new(t.ENCOUNTER)
	setup.set_secondary("Warrior", "Ranger")
	setup.equip("Warrior", &"keen_strike", 0)
	setup.builds.Warrior.adjust("Tactics", 1)
	for level in [1, 20]:
		setup.set_level(level)
		for choice in ["Bow", "Two-handed sword"]:
			setup.set_weapon("Warrior", choice)
			var state := BattleState.new(setup.snapshot())
			var actor := state.units[0]
			var target := state.units[3]
			var expected := 8 if choice == "Bow" else 10
			var context := EffectContext.new(0, actor, target, actor.definition.basic_attack, [])
			actor.definition.basic_attack.effects[0].resolve(context)
			t.check(context.damage == expected, "basic hit follows equipment across levels")
			target.apply_status(preload("res://content/statuses/mark.tres"), 0)
			var keen := actor.loadout.slots[0].definition
			context = EffectContext.new(1, actor, target, keen, [])
			keen.effects[0].resolve(context)
			t.check(context.damage == (47 if choice == "Bow" else 59), "marked bonus uses weapon and Tactics")
			t.check(target.has_status(&"Mark"), "Keen Strike preserves Mark")


func run(t) -> bool:
	test_weapon_damage(t)
	test_primaries(t)
	test_new_skills(t)
	var setup := Setup.new(t.ENCOUNTER)
	for hero in setup.formation:
		var primary := setup.roster[hero].primary
		t.check(not setup.set_secondary(hero,hero) and not setup.set_secondary(hero,"Unknown"),"invalid profession")
		for option in Setup.CATALOG.professions:
			if option != primary:
				t.check(setup.set_secondary(hero,option.title) and setup.snapshot().party[setup.formation.find(hero)].primary == primary,"primary stays fixed")
				t.check(setup.set_weapon(hero,option.default_weapon.id),"secondary weapon available")
				var unit := setup.snapshot().party[setup.formation.find(hero)]
				t.check(unit.equipment.id == option.default_weapon.id and unit.equipment.attack_time == option.default_weapon.attack_time,"weapon and timing snapshot")
				t.check(setup.set_weapon(hero,primary.default_weapon.id),"restore primary weapon")
	setup.reset()
	t.check(setup.set_secondary("Cleric","Warrior") and setup.equip("Cleric",&"brace"),"shared defense")
	t.check(not setup.equip("Cleric",&"sweep") and not setup.equip("Cleric",&"execute"),"sword restriction")
	t.check(setup.set_secondary("Warrior","Ranger") and not setup.equip("Warrior",&"interrupt"),"bow restriction")
	t.check(setup.equip("Warrior",&"venom_dart"),"weapon-neutral Ranger skill")
	setup.set_secondary("Warrior","Cleric")
	t.check(setup.equip("Warrior",&"heal") and setup.bars.Cleric.size() == 3,"secondary transfer")
	setup.toggle_manual(&"heal")
	var build := setup.builds.Warrior
	for i in 2:
		build.adjust("Strength",1)
		build.adjust("Devotion",1)
	t.check(build.remaining() == 1 and not build.adjust("Devotion",1),"shared budget")
	var snapshot := setup.snapshot()
	t.check(snapshot.party[0].priorities[1].skill.effects[0].amount == 36 and setup.rules[&"heal"].skill.effects[0].amount == 30,"local healing")
	var saved = JSON.parse_string(JSON.stringify(setup.serialize()))
	var copy := Setup.new(t.ENCOUNTER)
	t.check(copy.restore(saved) and copy.builds.Warrior.remaining() == 1 and copy.owner(&"heal") == "Warrior","build round trip")
	var corrupt = saved.duplicate(true)
	corrupt.professions.Warrior.attributes.Devotion = 3
	t.check(not copy.restore(corrupt) and copy.builds.Warrior.remaining() == 1,"reject overspend atomically")
	corrupt = saved.duplicate(true)
	corrupt.professions.Warrior = {}
	t.check(not copy.restore(corrupt),"reject illegal loadout")
	setup.set_secondary("Warrior","Sorcerer")
	t.check(not setup.owner(&"heal") and not setup.reserved.has(&"heal") and build.remaining() == 7,"return invalid skills and refund")
	t.check(snapshot.party[0].secondary.title == "Cleric","isolated snapshot")
	setup = Setup.new(RAID)
	for entry in [["Warrior","Sorcerer",&"fireball"],["Ranger","Warlock",&"silence"],["Cleric","Paladin",&"rally"]]:
		setup.set_secondary(entry[0],entry[1])
		t.check(setup.equip(entry[0],entry[2],0),"equip " + entry[1])
	var route := setup.route()
	t.check(route.back().party[1].secondary.title == "Warlock","route persistence")
	var sim := BattleSimulation.new(route[0],PriorityAI.new())
	var u := sim.state.units
	for i in 3:
		u[i].health -= 40
	sim.advance(1.3)
	for i in 3:
		t.check(u[i].health == u[i].definition.max_health-22,"Rally heals each living ally")
		t.check(u[i+3].health <= u[i+3].definition.max_health-25,"Fireball damages each foe")
	sim.advance(1)
	t.check(u[4].loadout.get_slot(0).remaining > 0,"Silence interrupts Barrage")
	setup.reset()
	t.check(setup.builds.Warrior.secondary == null and setup.builds.Warrior.remaining() == 13,"reset")
	test_weapons(t)
	return true


func test_primaries(t) -> void:
	var setup := Setup.new(t.ENCOUNTER)
	var original := setup.serialize()
	for hero in setup.formation.duplicate():
		for primary in setup.catalog.professions:
			setup.reset()
			if primary.id != hero:
				t.check(setup.set_primary(hero,primary.id),"select primary " + primary.title)
			var unit := setup.snapshot().party[setup.formation.find(hero)]
			t.check(unit.primary == primary and unit.instance_id == hero and unit.appearance == setup.templates[primary.id].appearance,"independent identity and appearance")
			t.check(unit.equipment == primary.default_weapon and not setup.set_secondary(hero,primary.id),"primary weapon and exclusion")
			for other in setup.catalog.professions:
				if other != primary:
					t.check(setup.set_secondary(hero,other.id) and setup.set_weapon(hero,other.default_weapon.id),"hybrid " + primary.title + "/" + other.title)
	setup.reset()
	setup.set_secondary("Warrior","Sorcerer")
	setup.builds.Warrior.adjust("Fire Mastery",1)
	setup.builds.Warrior.adjust("Strength",1)
	setup.equip("Warrior",&"fireball")
	setup.toggle_manual(&"fireball")
	setup.toggle_manual(&"execute")
	setup.set_primary("Warrior","Sorcerer")
	t.check(setup.builds.Warrior.secondary == null and setup.builds.Warrior.remaining() == 10,"promote secondary and refund outgoing ranks")
	t.check(setup.bars.Warrior == [&"fireball",&"arcane_barrier",&"flame_lance"] and setup.reserved == [&"fireball"],"retain compatible priorities and reservations")
	setup.set_primary("Ranger","Sorcerer")
	t.check(setup.bars.Ranger == [&"mark"] and setup.owner(&"fireball") == "Warrior","duplicates do not steal skills")
	setup.formation.reverse()
	var copy := Setup.new(t.ENCOUNTER)
	t.check(copy.restore(JSON.parse_string(JSON.stringify(setup.serialize()))) and copy.hero_name("Warrior") == "Sorcerer 1" and copy.hero_name("Ranger") == "Sorcerer 2","numbered duplicates survive reorder and save")
	var bad := setup.serialize()
	bad.professions.Cleric.primary = "Unknown"
	t.check(not copy.restore(bad) and copy.builds.Cleric.primary.id == "Cleric","invalid primary rejected atomically")
	var run_state := preload("res://party/adventure.gd").new(setup)
	t.check(not run_state.party.set_primary("Warrior","Ranger"),"primary locked during a route")
	var saved := run_state.serialize()
	var restored := preload("res://party/adventure.gd").new(copy)
	t.check(restored.restore(JSON.parse_string(JSON.stringify(saved))) and restored.party.primary_locked,"restore primary lock")
	setup.set_primary("Cleric","Paladin")
	saved.party = setup.serialize()
	t.check(not restored.restore(saved),"reject checkpoint with a different primary")
	original.version = 2
	for entry in original.professions.values():
		entry.erase("primary")
	original.copies.erase("life_drain")
	t.check(copy.restore(original) and copy.hero_name("Warrior") == "Warrior" and copy.rules.has(&"life_drain"),"migrate v2 party and grant new reserve skills")
	setup.reset()
	t.check(setup.formation == ["Warrior","Ranger","Cleric"] and setup.roster.Warrior.primary.id == "Warrior","reset original party")


func test_new_skills(t) -> void:
	var setup := Setup.new(RAID)
	for i in 3:
		setup.set_primary(setup.formation[i],["Paladin","Sorcerer","Warlock"][i])
	# Mark is shared and survives the Ranger switch. Exercise the pure starter bar.
	setup.unequip(&"mark")
	var sim := BattleSimulation.new(setup.snapshot(),PriorityAI.new())
	var units := sim.state.units
	t.check(units[0].definition.max_health == 175 and units[1].definition.max_energy == 80 and units[2].definition.max_health == 130,"primary base stats")
	var events: Array[BattleEvent] = []
	var target := units[3]
	var caster := units[2]
	var skill := setup.rules[&"life_drain"].skill
	var context := EffectContext.new(0,caster,target,skill,events)
	caster.health = 60
	context.guard(12)
	skill.effects[0].resolve(context)
	t.check(caster.health == 66 and context.last_hit.amount == 12,"drain after mitigation")
	target.health = 4
	skill.effects[0].resolve(context)
	t.check(caster.health == 68 and not target.health,"drain excludes overkill")
	skill = setup.rules[&"withering_hex"].skill
	context = EffectContext.new(0,caster,units[4],skill,events)
	skill.effects[0].resolve(context)
	skill.effects[0].resolve(context)
	t.check(events.back().refreshed and units[4].in_category(StatusDefinition.Category.CURSE).size() == 1,"hex refreshes without stacking")
	context.periodic_hit(units[4].statuses[0])
	t.check(events.back().amount == 5,"hex damage")
	skill = setup.rules[&"flame_lance"].skill
	skill.effects[0].resolve(EffectContext.new(0,units[1],units[4],skill,events))
	t.check(events.back().amount == 32 and skill.requirement(units[1].definition.primary,null,units[0].definition.equipment) != "","staff lance")
	sim = BattleSimulation.new(setup.snapshot(),PriorityAI.new())
	units = sim.state.units
	units[2].health -= 40
	sim.advance(1.25)
	for i in 3:
		t.check(units[i].has_status(&"ArcaneBarrier"),"barrier covers each ally")
	sim = BattleSimulation.new(setup.snapshot(),PriorityAI.new())
	sim.advance(.95)
	t.check(sim.state.units[0].has_status(&"SacredWard"),"ward covers front")
	var hammer := setup.rules[&"hammerfall"].skill
	sim = BattleSimulation.new(setup.snapshot(),PriorityAI.new())
	sim.step()
	context = EffectContext.new(1,sim.state.units[0],sim.state.units[4],hammer,events)
	for effect in hammer.effects:
		effect.resolve(context)
	t.check(sim.state.units[4].action == null and context.damage == 29,"hammer interrupts and deals damage")


func test_weapons(t) -> void:
	var setup := Setup.new(t.ENCOUNTER)
	t.check(not setup.set_weapon("Warrior","Bow"),"unqualified weapon rejected")
	setup.set_secondary("Warrior","Ranger")
	setup.equip("Warrior",&"sweep")
	setup.equip("Warrior",&"brace")
	setup.toggle_manual(&"execute")
	setup.toggle_manual(&"brace")
	var prior := setup.snapshot()
	t.check(setup.set_weapon("Warrior","Bow"),"equip bow")
	t.check(setup.bars.Warrior == [&"brace"] and setup.reserved == [&"brace"],"release only incompatible skills and reservations")
	t.check(setup.equip("Warrior",&"interrupt") and not setup.equip("Warrior",&"execute"),"bow skills enabled and sword skills disabled")
	var route := setup.route()
	var bow := route[2].party[0]
	t.check(bow.equipment.id == "Bow" and prior.party[0].equipment.id == "Two-handed sword","route and snapshot isolation")
	t.check(is_equal_approx(bow.basic_attack.duration(bow),1.3),"bow attack timing")
	var sim := BattleSimulation.new(route[0],PriorityAI.new())
	sim.step()
	t.check(sim.queue_skill(0,1,3).is_empty(),"secondary weapon manual activation")
	sim.advance(3)
	t.check(sim.state.units[3].loadout.get_slot(0).remaining > 0,"secondary bow interrupts")
	var saved = JSON.parse_string(JSON.stringify(setup.serialize()))
	var copy := Setup.new(t.ENCOUNTER)
	t.check(copy.restore(saved) and copy.snapshot().party[0].equipment.id == "Bow","weapon save round trip")
	saved.professions.Warrior.weapon = "Wand"
	t.check(not copy.restore(saved) and copy.snapshot().party[0].equipment.id == "Bow","reject invalid weapon atomically")
	saved.professions.Warrior.weapon = "Two-handed sword"
	t.check(not copy.restore(saved),"reject saved bow skill on sword")
	setup.set_secondary("Warrior","Cleric")
	t.check(setup.snapshot().party[0].equipment.id == "Two-handed sword" and not setup.owner(&"interrupt"),"secondary replacement resets weapon")
	setup.set_secondary("Cleric","Warrior")
	t.check(setup.set_weapon("Cleric","Two-handed sword") and setup.equip("Cleric",&"execute"),"secondary sword unlocks execute")
	setup.reset()
	var legacy := setup.serialize()
	legacy.version = 1
	for entry in legacy.professions.values():
		entry.erase("weapon")
	t.check(not copy.restore(legacy),"unsupported saves rejected")
