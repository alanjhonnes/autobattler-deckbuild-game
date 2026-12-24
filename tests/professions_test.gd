extends RefCounted

const Setup = preload("res://party/party_setup.gd")
const RAID = preload("res://content/encounters/bombardier.tres")


func run(t) -> bool:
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
