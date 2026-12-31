extends RefCounted

const Base = preload("res://tests/combat_mechanics_test.gd")
const Skills = preload("res://tests/skill_scaling_test.gd")
const Phase = VisualEffectContext.Phase
const Art = preload("res://combat/view/vfx/insignia.gd")
const Shot = preload("res://content/skills/blinding_shot.tres")
const Blind = preload("res://content/statuses/blind.tres")

class Field:
	var state: BattleState
	var dispatcher := VisualEffectDispatcher.new()
	var contacts: Array[SkillVisual] = []
	var audio_cues := []
	func _init(battle: BattleState) -> void:
		state = battle
		dispatcher.bind(state)
	func contact(_event, style, _anchor, _source, _delay) -> void:
		contacts.append(style)
	func play(events: Array[BattleEvent]) -> void:
		for e in events: dispatcher.dispatch(e,self)

func skill(key: String) -> SkillDefinition:
	return load("res://content/skills/"+key+".tres")

func run(t) -> bool:
	var symbols := {}
	var lanes := {}
	for key in Skills.CASES:
		var data := skill(key)
		var art := data.visual
		t.check(art.resource_path.ends_with("/"+key+".tres") and art.validate().is_empty(),key+" owns a valid profile")
		t.check(Art.PATHS.has(art.icon) and not symbols.has(art.icon),key+" unique engraving")
		symbols[art.icon] = true
		t.check(art.impact.components[0].symbol == art.icon and not art.projectile,key+" contact agrees with icon")
		if data.type_flags == SkillTypeRegistry.bit(&"signet"):
			t.check(not art.persistent,key+" no lingering signet")
			continue
		var status: StatusDefinition = load("res://content/statuses/"+key+".tres")
		t.check(status.visual == art and status.icon == art.icon and art.persistent != null,key+" status has persistent art")
		if status is EmpowermentDefinition:
			var part = art.persistent.components[0]
			t.check(not lanes.has(part.lane),key+" distinct orbit")
			lanes[part.lane] = part
			var overlay: SkillVisual = status.empowered_visual
			t.check(overlay.casting and overlay.projectile and overlay.impact and overlay.valid_style(),key+" all overlay phases")
	t.check(symbols.size() == 18 and lanes.size() == 4,"all profiles covered")
	for time in [0.0,0.5,3.0]:
		for i in 4:
			for j in i:
				var p: Vector2 = lanes[i].orbit(Vector2.ZERO,time)
				t.check(p.distance_to(lanes[j].orbit(Vector2.ZERO,time)) > 34,"staggered glyphs keep separate lanes")
	_sigils(t)
	_weapons(t)
	_outcomes(t)
	return true

func _sigils(t) -> void:
	var sim := Base.new()._fight(t,[skill("sigil_of_amplification"),skill("sigil_of_torment"),
		skill("sigil_of_celerity"),skill("withering_hex")])
	var field := Field.new(sim.state)
	var hero := sim.state.units[0]
	for i in 3: sim.start(hero,hero.loadout.slots[i],hero)
	sim.start(hero,hero.loadout.slots[3],sim.state.units[1])
	field.play(sim.events)
	var id := hero.action.activation_id
	var ctx := VisualEffectContext.new()
	field.dispatcher.attach(ctx,id)
	t.check(ctx.overlays.size() == 3,"all applicable Sigils on the same activation")
	var haste := hero.status_index.first(&"sigil_of_celerity") as EmpowermentState
	t.check(haste.uses == 1 and hero.status_index.empowerments().size() == 1,"one glyph with one charge remains")
	var start := sim.events.size()
	sim.advance(1)
	field.play(sim.events.slice(start))
	field.dispatcher.prune(sim.state)
	t.check(field.dispatcher.empowered.is_empty() and ctx.overlays.size() == 3,"contacts retain overlays after activation cleanup")
	ctx.reset()
	t.check(ctx.overlays.is_empty() and ctx.uses == 0 and ctx.grip == Vector2.ZERO,"pool clears overlay state")

func _weapons(t) -> void:
	for pair in [["apply_poison","flame_weapon"],["sharpen_blade","consecrated_weapon"],
			["sharpen_blade","radiant_weapon"],["sharpen_blade","vampiric_weapon"]]:
		var sim := Base.new()._fight(t,[skill(pair[0]),skill(pair[1]),Shot])
		var hero := sim.state.units[0]
		hero.health = 75
		for i in 2:
			sim.start(hero,hero.loadout.slots[i],hero)
			sim.advance(1.6)
		var field := Field.new(sim.state)
		var start := sim.events.size()
		sim.start(hero,hero.loadout.slots[2],sim.state.units[1])
		sim.advance(0.6)
		field.play(sim.events.slice(start))
		for key in pair:
			var stack := hero.status_index.first(StringName(key))
			t.check(stack and stack.definition.visual.persistent and skill(key).visual in field.contacts,key+" has a separate on-hit contact")
		t.check(Shot.visual in field.contacts,"weapon overlays preserve original attack")
		if pair[1] == "vampiric_weapon":
			t.check(sim.events.any(func(e): return e.kind == BattleEvent.HEAL and e.transfer_source == 1 and e.amount == 5),"return motes follow the actual life stolen")
		if pair[1] == "consecrated_weapon":
			t.check(field.contacts.count(skill(pair[1]).visual) == 2,"consecration has both damage and healing contacts")

func _outcomes(t) -> void:
	var interrupt := skill("signet_of_disruption")
	for casting in [false,true]:
		var duel := Base.new()._fight(t,[interrupt])
		var caster := duel.state.units[0]
		var enemy := duel.state.units[1]
		if casting: duel.start(enemy,enemy.loadout.slots[0],caster)
		duel.start(caster,caster.loadout.slots[0],enemy)
		duel.advance(.25)
		var feedback := Field.new(duel.state)
		feedback.play(duel.events)
		t.check((interrupt.visual in feedback.contacts) == casting,"rune fracture requires a successful interrupt")
	var rally := skill("fear_no_evil")
	for cursed in [false,true]:
		var duel := Base.new()._fight(t,[rally])
		var caster := duel.state.units[0]
		if cursed: caster.apply_status(preload("res://content/statuses/withering_hex.tres"),1,1,5)
		duel.start(caster,caster.loadout.slots[0],caster)
		var feedback := Field.new(duel.state)
		feedback.play(duel.events)
		t.check(rally.visual in feedback.contacts and (rally.visual.cues[0].visual in feedback.contacts) == cursed,"chains only break on actual curse removal")
	var mercy := skill("signet_of_mercy")
	var sim := Base.new()._fight(t,[mercy,Shot],3)
	var hero := sim.state.units[0]
	var target := sim.state.units[1]
	var ctx := EffectContext.new(0,hero,hero,mercy,sim.events)
	for hp in [30,80]:
		hero.health = hp
		mercy.effects[0].resolve(ctx)
		t.check(ctx.last_health_event.boosted_heal == (hp == 30),"Mercy uses pre-heal threshold")
	for effect in skill("signet_of_vigor").effects: effect.resolve(ctx)
	t.check(ctx.last_health_event.contributors.size() == 3,"Vigor records living enemies")
	hero.health = 80
	ctx = EffectContext.new(0,hero,target,skill("signet_of_retribution"),sim.events)
	skill("signet_of_retribution").effects[0].resolve(ctx)
	t.check(ctx.last_health_event.contributors == PackedInt32Array([0]),"Retribution records injured contributors")
	var hunt := skill("signet_of_the_hunt").prepared({"Marksmanship":20})
	var first := sim.events.size()
	hunt.effects[0].resolve(EffectContext.new(0,hero,target,hunt,sim.events))
	t.check(sim.events[first].stacks_applied == 7,"Hunt records new stacks on the first contact")
	for blind in [false,true]:
		sim = Base.new()._fight(t,[skill("aim_for_the_eyes"),Shot])
		hero = sim.state.units[0]
		target = sim.state.units[1]
		if blind: target.apply_status(Blind,0)
		sim.start(hero,hero.loadout.slots[0],hero)
		var field := Field.new(sim.state)
		first = sim.events.size()
		sim.start(hero,hero.loadout.slots[1],target)
		sim.advance(.6)
		field.play(sim.events.slice(first))
		t.check((skill("aim_for_the_eyes").visual in field.contacts) == blind,"precision glint only when Blind already applied")
