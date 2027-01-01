extends SceneTree

const Cases = preload("res://app/dev/vfx_scenarios.gd")
const Lab = preload("res://app/dev/vfx_lab.gd")
const Cue = preload("res://combat/view/presentation_cue.gd")
const Phase = VisualEffectContext.Phase
var checks := 0
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr("FAIL ",message)

func _resources() -> void:
	for file in ResourceLoader.list_directory("res://content/visuals"):
		if not file.ends_with(".tres"): continue
		var data: SkillVisual = load("res://content/visuals/"+file)
		check(data != null and data.validate().is_empty() and data.impact != null and data.casting != null,file)
	for directory in ["aura","cast","flight","impact"]:
		var folder: String = "res://content/vfx/"+directory+"/"
		for file in ResourceLoader.list_directory(folder):
			if file.ends_with(".tres"):
				var phase: VisualPhase = load(folder+file)
				check(phase != null and phase.valid(),file)
	var phase := VisualPhase.new()
	check(not phase.valid(),"Empty phase")
	var part := SparkEffect.new()
	part.key = &"sparks"
	part.delay = .25
	part.duration = .5
	phase.components.append(part)
	check(phase.valid() and phase.lifetime(30) == 45,"Delayed component extends contact")
	part.count = -1
	check(not phase.valid(),"Negative count")
	part.count = 3
	part.direction = NAN
	check(not phase.valid(),"Non-finite fragment direction")
	part.direction = 0
	part.origin_span = Vector2(INF,0)
	check(not phase.valid(),"Non-finite fragment origin")
	part.origin_span = Vector2.ZERO
	var blade := SlashEffect.new()
	blade.sweep = 1.1
	check(not blade.valid(),"Sweep outside phase")
	blade.sweep = .4
	blade.ragged = -1
	check(not blade.valid(),"Negative edge roughness")
	phase.components.append(part)
	check(not phase.valid(),"Duplicate keys")
	phase.components = [TrailEffect.new()]
	check(not phase.valid(),"Trail requires a projectile sampler")
	var path := ProjectileProfile.new()
	path.samples = 0
	path.components = [ProjectileBodyEffect.new()]
	check(not path.valid(),"Invalid sampling rejected")
	var ctx := VisualEffectContext.new()
	ctx.duration = 60
	ctx.elapsed = 10
	check(part.progress(ctx) < 0,"Hidden before delay")
	ctx.elapsed = 30
	check(is_equal_approx(part.progress(ctx),.5),"Independent component timing")
	ctx.elapsed = 45
	check(part.progress(ctx) < 0,"Hidden at end")
	ctx.looping = true
	check(part.progress(ctx) == 0,"Loop wraps")
	path.samples = 4
	ctx.trail.resize(4)
	ctx.tip = Vector2.ZERO
	ctx.target = Vector2(100,0)
	path.height = 50
	path.trace(ctx,.5,true)
	check(ctx.point == Vector2(50,-50),"Parabolic halfway point")
	path.trajectory = ProjectileProfile.Path.STRAIGHT
	path.trace(ctx,.5,true)
	check(ctx.point == Vector2(50,0),"Straight halfway point")

func _pools() -> void:
	var runtime := VisualEffectRuntime.new()
	runtime.budget = VisualEffectBudget.new()
	runtime.budget.particles = 10
	runtime.budget.lights = 2
	runtime.begin(0,1)
	check(runtime.reserve(8) == 8 and runtime.reserve(8) == 2 and runtime.suppressed == 6,"Particle cap")
	for i in 4:
		runtime.offer(Vector2.ZERO,Vector2.ZERO,Color.WHITE,4-i,100,i,9-i)
	check(runtime.lit == 2 and runtime.lamps[0].priority == 3 and runtime.lamps[1].priority == 2,"Priority beats brightness")
	runtime.begin(1,1)
	check(runtime.lit == 0 and runtime.particles == 0,"Per-frame reset")
	var p := runtime.take(Phase.CONTACT)
	p.event = BattleEvent.new(3,0,0,"Test",BattleEvent.HEAL)
	p.overlays.append(SkillVisual.new())
	p.targets.append(Vector2.ONE)
	p.simple = true
	p.start = 91
	p.key = 12
	p.initial_impacts = 18
	runtime.release(p)
	var next := runtime.take(Phase.CONTACT)
	check(next.start == 0 and next.key == 0,"No fragment seed carried across pooled contacts")
	check(next.initial_impacts == -1,"No crowd setting carried across pooled contacts")
	check(next == p and not next.event and not next.simple and next.overlays.is_empty() and next.targets.is_empty(),"Reset pooled references")

func _dispatch(lab) -> void:
	var field = lab.field
	var e := BattleEvent.new(1,0,1,"Probe",BattleEvent.STATUS,&"probe")
	e.activation_id = 100
	e.anchor_id = 2
	e.status_id = &"test"
	e.application_version = 1
	var data := SkillVisual.new()
	var cue := Cue.new()
	cue.event = e.kind
	cue.scope = Cue.Scope.APPLICATION
	cue.conditions = [Cue.Condition.REFRESHED]
	cue.anchor = Cue.Anchor.ORIGINAL_TARGET
	cue.visual = preload("res://content/vfx/restore.tres")
	cue.delay = .25
	data.cues.append(cue)
	field.profiles[0][e.skill_id] = data
	var size: int = field.pulses.size()
	e.applied = false
	field.react(e)
	check(field.pulses.size() == size,"No success on rejection")
	e.applied = true
	e.refreshed = true
	field.react(e)
	e.tick += 1
	field.react(e)
	check(field.pulses.size() == size+1 and field.pulses.back().start == 16,"Once per application with delayed start")
	check(field.pulses.back().point == lab.view.cards[2].actor.chest(),"Original anchor")
	e.application_version += 1
	field.react(e)
	check(field.pulses.size() == size+2,"Accepted refresh")
	cue.scope = Cue.Scope.ACTIVATION
	field.react(e)
	e.target_id = 2
	field.react(e)
	check(field.pulses.size() == size+3,"Once per activation")
	e.activation_id += 1
	field.react(e)
	check(field.pulses.size() == size+4,"Distinct activation")
	cue.scope = Cue.Scope.EVENT
	var extra := Cue.new()
	extra.event = e.kind
	extra.visual = preload("res://content/vfx/consume.tres")
	data.cues.append(extra)
	field.react(e)
	check(field.pulses.size() == size+6,"All matching cues")
	var passive := BattleEvent.new(1,0,1,"Test",BattleEvent.HEAL,e.skill_id)
	passive.origin = BattleEvent.Origin.PASSIVE
	passive.emitter_id = &"probe"
	field.dispatcher.passives[passive.emitter_id] = extra.visual
	field.react(passive)
	check(field.pulses.back().style == extra.visual,"Passive profile wins over identical skill ID")

const Passive = preload("res://tests/run_tests.gd").Passive
const Base = preload("res://tests/combat_mechanics_test.gd")

func _stacked_visuals(view) -> void:
	var sim := Base.new()._fight(self,[preload("res://content/skills/sigil_of_amplification.tres"),
		preload("res://content/skills/sigil_of_celerity.tres"),preload("res://content/skills/fireball.tres")])
	var hero := sim.state.units[0]
	var field = view.get_node("Field")
	view.bind(sim.state)
	for i in 2: sim.start(hero,hero.loadout.slots[i],hero)
	view.refresh(sim.events,false)
	check(field.persistent.size() == 2 and field.persistent[1].uses == 2,"two separate orbits and initial charges")
	await process_frame
	sim.start(hero,hero.loadout.slots[2],sim.state.units[1])
	var due := hero.action.due
	sim.step()
	view.refresh(sim.events,false)
	check(field.persistent.size() == 1 and field.persistent[0].uses == 1,"one Celerity pip after spending both Sigils")
	check(field.charges.size() == 1 and field.charges[0].overlays.size() == 2,"both cast overlays")
	await process_frame
	while sim.state.tick < due-1: sim.step()
	view.refresh(sim.events,false)
	check(field.shots.size() == 1 and field.shots[0].overlays.size() == 2,"both projectile overlays")
	await process_frame
	sim.step()
	view.refresh(sim.events,false)
	check(field.pulses.any(func(p): return p.event.kind == BattleEvent.HIT and p.overlays.size() == 2),"both impact overlays")
	await process_frame
	sim = Base.new()._fight(self,[preload("res://content/skills/apply_poison.tres"),
		preload("res://content/skills/flame_weapon.tres"),preload("res://content/skills/blinding_shot.tres")])
	hero = sim.state.units[0]
	view.bind(sim.state)
	for i in 2:
		sim.start(hero,hero.loadout.slots[i],hero)
		sim.advance(.75)
		view.refresh(sim.events,false)
		await process_frame
		sim.advance(.85)
		view.refresh(sim.events,false)
	check(field.persistent.size() == 2 and field.persistent[0].grip != field.persistent[0].tip,"two independently anchored weapon layers")
	sim.start(hero,hero.loadout.slots[2],sim.state.units[1])
	sim.advance(.6)
	view.refresh(sim.events,false)
	for key in [&"apply_poison",&"flame_weapon"]:
		check(field.pulses.any(func(p): return p.event.emitter_id == key and p.profile != null),"render hit payload "+str(key))
	await process_frame
	hero.remove_status(&"apply_poison")
	sim.step()
	view.refresh(sim.events,false)
	check(field.persistent.size() == 1 and field.persistent[0].style.icon == &"brand","removing the coating leaves the Imbuement")
	await process_frame

func _workbench_snapshot() -> void:
	var source := preload("res://content/skills/fireball.tres")
	var draft := source.duplicate() as SkillDefinition
	draft.visual = source.visual.duplicate_deep(Resource.DEEP_DUPLICATE_ALL)
	draft.visual.tint = Color.CYAN
	var delayed := Cue.new()
	delayed.event = BattleEvent.HIT
	delayed.visual = preload("res://content/vfx/recovery.tres")
	delayed.delay = 2.0
	delayed.replace_default = false
	draft.visual.cues.append(delayed)
	var extra := ApplyStatusEffect.new()
	extra.status = preload("res://content/statuses/blind.tres").duplicate()
	draft.effects = source.effects.duplicate()
	draft.effects.append(extra)
	var lab := Lab.new()
	lab.draft = draft
	root.add_child(lab)
	lab.set_process(false)
	check(lab.action.skill == draft and source not in lab.skills,"Draft replaces only its catalog entry")
	check(lab.field.dispatcher.statuses.get(extra.status.id) == extra.status,"Draft status registered before playback")
	check(lab.field.profiles[0][draft.id] == draft.visual and source.visual.tint != Color.CYAN,"Draft bound without mutating the catalog")
	lab.search.text = "fireball"
	lab._filter()
	check(lab.skills.has(draft) and not lab.skills.has(source),"Filtering keeps draft")
	lab._impact()
	check(lab.field.pulses.any(func(p): return p.profile == draft.visual.impact),"Draft impact through real dispatcher")
	check(lab._end_tick() > lab.action.due + 120,"Lab retains delayed workbench cues past the ordinary loop")
	lab.elapsed = lab.action.due + 121
	lab._refresh()
	check(lab.field.pulses.any(func(p): return p.profile == delayed.visual.impact and p.elapsed == 1),"Delayed cue becomes visible on its authored tick")
	lab.mode.select(Lab.Mode.SIMULATION)
	lab._play()
	check(lab.field.profiles[0][draft.id] == draft.visual and lab.draft_end == 0,"Simulation rebinds the draft and resets the isolated timeline")
	lab.view.feedback.stop_combat()
	lab.queue_free()
	await process_frame


func _run() -> void:
	await _workbench_snapshot()
	_resources()
	_pools()
	var lab := Lab.new()
	root.add_child(lab)
	lab.set_process(false)
	lab.loop.button_pressed = false
	lab.diagnostics.show()
	for index in Cases.Case.IDLE:
		lab.scenario.select(index+1)
		lab._play()
		check(lab.state.units.size() in [6,18],Cases.NAMES[index])
		lab._pause()
		lab._step()
		check(lab.state.tick == 1 and lab.paused,"Single simulation tick")
		if index == Cases.Case.STORM:
			_dispatch(lab)
			lab._play()
		if index == Cases.Case.VOLLEY:
			lab.elapsed = 20
			lab._refresh()
			var bow: float = lab.view.cards[0].actor.draw_bow
			lab._refresh()
			check(bow > 0 and lab.view.cards[0].actor.draw_bow == bow,"Paused bow keeps its draw")
			var time: float = lab.field.clock
			lab.field.time_offset += 1
			lab.field.refresh()
			check(is_equal_approx(time+1,lab.field.clock),"Arena Viewer idle clock invalidates frame")
		if index == Cases.Case.POWER:
			var aura := false
			var shot := false
			var hit := false
			for i in 130:
				lab._step()
				aura = aura or not lab.field.persistent.is_empty()
				for projectile in lab.field.shots:
					if projectile.overlays: shot = true
				for pulse in lab.field.pulses:
					if pulse.event.kind == BattleEvent.HIT and pulse.overlays: hit = true
			check(aura and shot and hit,"Persistent grant, empowered flight and impact")
			check(lab.events.any(func(e): return e.kind == BattleEvent.CONSUME),"Real empowerment consumed")
		elif index == Cases.Case.LIGHTS:
			lab.elapsed = 66
			lab._refresh()
			var field = lab.field
			check(field.shots.size() == 162 and field.runtime.trails == 12,"162 paths with bounded detailed trails")
			check(field.lit == 8,"Paired light limit")
			var before: int = field.diagnostics().frames
			lab._refresh()
			check(field.diagnostics().frames == before,"No rebuild on pause")
			lab._step()
			var created: int = field.runtime.allocated
			lab._step()
			check(field.runtime.allocated == created and field.runtime.reused > 0,"Steady state reuse")
			for button in lab.layer_buttons: button.button_pressed = false
			lab._layers_changed()
			check(field.lit == 0 and field.shots.is_empty(),"Layer isolation")
			for button in lab.layer_buttons: button.button_pressed = true
			lab._layers_changed()
			check(field.shots.size() == 162,"Layer restore while paused")
			lab.solo.item_selected.emit(1)
			check(field.runtime.solo == lab.parts[0],"Solo component")
			lab.solo.item_selected.emit(0)
			lab._impact()
			check(field.pulses.size() > 0 and field.runtime.impacts <= field.runtime.budget.impacts,"Saturated impact budget")
		else:
			lab._impact()
			check(lab.state.tick > 1 and lab.paused,"Advance to next contact")
		await process_frame
	lab.scenario.select(0)
	lab._play()
	check(lab.field.dispatcher.empowered.is_empty() and lab.field.persistent.is_empty(),"Restart discards overlays")
	await _stacked_visuals(lab.view)
	lab.view.feedback.stop_combat()
	lab.queue_free()
	await process_frame
	await process_frame
	print("Visual runtime checks = ",checks,", failures = ",failures)
	quit(1 if failures else 0)
