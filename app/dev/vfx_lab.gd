extends "res://app/screen.gd"

signal closed

const CATALOG = preload("res://content/catalog.tres")
const Library = preload("res://party/skill_library.gd")
const Regeneration = preload("res://combat/effects/regeneration_behavior.gd")
const EFFECTS := ["All effects","Projectile","Damage","Healing","Protection","Status","Stance","Interrupt","Cleanse"]
const HEADER := 122
const FOOTER := 182
const ArenaDefinition = preload("res://combat/view/arena_definition.gd")
const SPEEDS := [0.1, 0.25, 0.5, 1.0, 2.0]
enum Mode { SINGLE, TRIPLE, ENEMY_DEATH, HERO_DEATH, SIMULATION }

class PreviewPolicy extends PriorityAI:
	func choose(_actor: CombatantState, _state: BattleState) -> Choice:
		return null

var simulation: BattleSimulation
const Cases = preload("res://app/dev/vfx_scenarios.gd")
const LAYERS := ["ambient","projectiles","lights","overlays","combat"]
var cases := Cases.new()
var scenario: OptionButton
var solo: OptionButton
var parts: Array[VisualComponent] = []
var diagnostics := Panel.new()
var stats: Label
var layer_buttons: Array[CheckBox] = []

var view = preload("res://combat/view/battle_view.tscn").instantiate()
var arena = view.get_node("Arena")
var field = view.get_node("Field")
var stage := Control.new()
var bar := Control.new()
var top := Control.new()
var draft: SkillDefinition
var draft_end := 0
var pool: Array[SkillDefinition] = []
var skills: Array[SkillDefinition] = []
var search := LineEdit.new()
var effect_filter: OptionButton
var profession_filter: OptionButton
var timing_filter: OptionButton
var target_filter: OptionButton
var match_count: Label
var empty: Label
var previous: Button
var next: Button
var levels: Array[ArenaDefinition] = []
var skill_picker: OptionButton
var level_picker: OptionButton
var mode: OptionButton
var speed: OptionButton
var loop: Button
var auto_cycle: Button
var cycle_start := 0
var flash: Button
var numbers: Button
var shake: Button
var pause: Button
var readout: Label
var progress := ProgressBar.new()
var state: BattleState
var action: ActiveAction
var events: Array[BattleEvent] = []
var elapsed := 0.0
var resolved := false
var paused := false


func _ready() -> void:
	stage.clip_contents = true
	stage.size = Vector2(1280,736)
	add_child(stage)
	stage.add_child(view)
	view.set_anchors_preset(PRESET_TOP_LEFT)
	view.size = Vector2(1280,736)
	for panel in ["Orders","Performance","Result"]:
		view.get_node(panel).hide()
	# Keep clicks out of battle targeting.
	var shield := Control.new()
	stage.add_child(shield)
	shield.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(top)
	add_child(bar)
	_controls()
	get_viewport().size_changed.connect(_layout)
	# Particle counters are finalized by the canvas draw callbacks.
	RenderingServer.frame_post_draw.connect(_update_diagnostics)
	_layout()
	_play()


func _layout() -> void:
	fit_screen(800,1280)
	top.position = Vector2((size.x-1232)/2,14)
	bar.position = Vector2(top.position.x,size.y-172)
	var height := size.y-HEADER-FOOTER
	var zoom := minf(size.x/arena.size.x,height/arena.size.y)
	view.scale = Vector2.ONE*zoom
	stage.size = arena.size*zoom
	stage.position = Vector2((size.x-stage.size.x)/2,HEADER+(height-stage.size.y)/2)
	empty.position = (size-empty.size)/2
	view.position = -arena.position*zoom


func _draw() -> void:
	box(0,0,size.x,size.y,DEEP)
	box(0,HEADER,size.x,size.y-HEADER-FOOTER,Color("090e18"))
	box(0,size.y-FOOTER,size.x,1,EDGE)


func _picker(parent: Control, x: int, width: int, items: Array) -> OptionButton:
	var picker := OptionButton.new()
	picker.fit_to_longest_item = false
	for item in items:
		picker.add_item(item)
	picker.position = Vector2(x,0)
	picker.size = Vector2(width,38)
	style(picker)
	for state_name in ["normal","hover","pressed","focus","disabled"]:
		picker.get_theme_stylebox(state_name).content_margin_left = 10
	parent.add_child(picker)
	return picker


func _toggle(title: String, x: int, width: int, enabled: bool) -> Button:
	var item := button(bar,title,title,Rect2(x,60,width,38),_refresh)
	item.toggle_mode = true
	item.button_pressed = enabled
	var update := func(on: bool):
		item.text = title + ("  ✓" if on else "  –")
		style(item,false,on)
	update.call(enabled)
	item.toggled.connect(update)
	return item


func _slider(title: String, x: int, property: String, minimum: float) -> void:
	caption(bar,title,Rect2(x,60,95,38),MUTED)
	var value := caption(bar,"100%",Rect2(x+210,60,65,38),IVORY)
	var slider := HSlider.new()
	slider.position = Vector2(x+84,60)
	slider.size = Vector2(116,38)
	slider.min_value = minimum
	slider.max_value = 2.0
	slider.step = 0.05
	slider.value = 1
	slider.value_changed.connect(func(v: float):
		field.set(property,v)
		value.text = "%d%%" % roundi(v*100)
		_refresh()
	)
	bar.add_child(slider)


func _controls() -> void:
	button(top,"Back","‹  Tools",Rect2(0,0,94,38),closed.emit)
	caption(top,"VFX & Game Feel",Rect2(116,0,250,38),GOLD,24,true)
	for skill in CATALOG.skills:
		if not draft or skill.id != draft.id: pool.append(skill)
	if draft: pool.append(draft)
	skills.assign(pool)
	skills.sort_custom(func(a,b): return a.title < b.title)
	previous = button(top,"Previous","‹",Rect2(355,0,38,38),_cycle.bind(-1))
	skill_picker = _picker(top,399,245,skills.map(func(s): return s.title))
	next = button(top,"Next","›",Rect2(650,0,38,38),_cycle.bind(1))
	previous.tooltip_text = "Previous matching skill  ["
	next.tooltip_text = "Next matching skill  ]"
	skill_picker.select(skills.find(draft if draft else preload("res://content/skills/fireball.tres")))
	mode = _picker(top,702,235,["Single target","Three targets","Enemy defeat","Hero defeat","Combat simulation"])
	_filters()
	for file in ResourceLoader.list_directory("res://content/arenas"):
		if file.ends_with(".tres"):
			var resource = load("res://content/arenas/"+file)
			if resource is ArenaDefinition:
				levels.append(resource)
	levels.sort_custom(func(a,b): return a.id < b.id)
	level_picker = _picker(top,951,281,levels.map(func(a): return "Arena   ·   "+String(a.id).capitalize()))
	level_picker.select(levels.find(arena.DEFAULT))
	for picker in [skill_picker,mode]:
		picker.item_selected.connect(func(_index: int):
			scenario.select(0)
			_play())
	level_picker.item_selected.connect(_play)

	button(bar,"Play","Trigger   R",Rect2(0,4,158,40),_play,true)
	pause = button(bar,"Pause","Pause",Rect2(170,4,118,40),_pause)
	button(bar,"Step","Step  +1",Rect2(300,4,116,40),_step)
	button(bar,"Impact","To impact",Rect2(428,4,136,40),_impact)
	speed = _picker(bar,576,116,["0.1×","0.25×","0.5×","1×","2×"])
	speed.position.y = 5
	speed.select(3)
	progress.position = Vector2(718,21)
	progress.size = Vector2(514,7)
	progress.show_percentage = false
	progress.add_theme_stylebox_override("background",frame(PANEL,EDGE))
	progress.add_theme_stylebox_override("fill",frame(GOLD,GOLD))
	bar.add_child(progress)
	loop = _toggle("Loop",0,96,true)
	loop.tooltip_text = "Repeat the current skill, or the entire filtered list during Auto-cycle."
	auto_cycle = _toggle("Auto-cycle",106,152,false)
	auto_cycle.tooltip_text = "Play every matching skill starting here. Turn off Loop for one pass."
	auto_cycle.toggled.connect(_toggle_cycle)
	flash = _toggle("Hit flash",268,124,true)
	numbers = _toggle("Numbers",402,130,true)
	shake = _toggle("Shake",542,108,false)
	_slider("FX scale",674,"effect_scale",0.25)
	_slider("Light",964,"light_strength",0.0)
	readout = caption(bar,"",Rect2(0,112,810,38),MINT)
	_inspector()


func _inspector() -> void:
	scenario = _picker(bar,824,235,["Selected skill"] + Cases.NAMES.slice(0,Cases.Case.IDLE))
	scenario.position.y = 112
	scenario.item_selected.connect(_play)
	var toggle := button(bar,"Diagnostics","Diagnostics",Rect2(1070,112,162,38),func():
		diagnostics.visible = not diagnostics.visible
		_update_diagnostics())
	toggle.tooltip_text = "Inspect live effects and isolate layers. Space pauses, period steps one tick."
	bar.add_child(diagnostics)
	diagnostics.hide()
	diagnostics.add_theme_stylebox_override("panel",frame(DEEP,EDGE))
	diagnostics.position = Vector2(884,-312)
	diagnostics.size = Vector2(348,300)
	caption(diagnostics,"Effect inspector",Rect2(16,7,256,32),GOLD,18,true)
	button(diagnostics,"Close","×",Rect2(297,6,36,32),diagnostics.hide)
	solo = _picker(diagnostics,15,318,["All components"])
	solo.position.y = 45
	solo.item_selected.connect(func(index: int):
		field.runtime.solo = parts[index-1] if index else null
		_layers_changed())
	for i in LAYERS.size():
		var box := CheckBox.new()
		box.text = LAYERS[i].capitalize()
		box.position = Vector2(14+160*(i%2),88+32*floori(i/2.0))
		box.size = Vector2(156,32)
		box.button_pressed = true
		box.pressed.connect(_layers_changed)
		layer_buttons.append(box)
		diagnostics.add_child(box)
	stats = caption(diagnostics,"",Rect2(16,185,320,108),MINT,14)


func _layers_changed() -> void:
	var off := PackedStringArray()
	for i in LAYERS.size():
		if not layer_buttons[i].button_pressed: off.append(LAYERS[i])
	field.set_layers(off)
	_refresh()


func _components() -> void:
	var previous: VisualComponent = field.runtime.solo
	parts.clear()
	solo.clear()
	solo.add_item("All components")
	var styles: Array[SkillVisual] = []
	if scenario.selected:
		for unit in state.units:
			for slot in unit.loadout.slots:
				styles.append(SkillVisual.for_skill(slot.definition,unit.definition))
	else:
		styles.append(field.styles[0].get(action.skill.id))
		styles.append(action.skill.visual)
	for status in field.dispatcher.statuses.values():
		styles.append(status.visual)
		if status is EmpowermentDefinition: styles.append(status.empowered_visual)
	for passive in field.dispatcher.passives.values(): styles.append(passive)
	var seen := {}
	while not styles.is_empty():
		var data: SkillVisual = styles.pop_front()
		if not data or seen.has(data): continue
		seen[data] = true
		for cue in data.cues: styles.append(cue.visual)
		for property in [&"casting",&"projectile",&"impact",&"persistent"]:
			var phase: VisualPhase = data.get(property)
			if not phase: continue
			for part in phase.components:
				if part in parts: continue
				parts.append(part)
				var label := phase.resource_path.get_file().get_basename() if not phase.is_built_in() else String(property).capitalize()
				solo.add_item("%s  /  %s" % [label,part.key])
	var index := parts.find(previous)
	solo.select(index+1)
	if index < 0: field.runtime.solo = null


func _update_diagnostics() -> void:
	if not diagnostics.is_visible_in_tree() or not state: return
	var data: Dictionary = field.diagnostics()
	stats.text = ("Tick %d    ·    %d casts    ·    %d impacts\n%d paths    ·    %d trails    ·    %d lights\n%d persistent    ·    %d particles\n%d contexts    ·    %d reuses\n%d particles skipped" % [
		state.tick,field.charges.size(),field.pulses.size(),field.shots.size(),data.trails,field.lit,
		data.persistent,data.particles,data.created,data.reused,data.suppressed])


func _filters() -> void:
	search.placeholder_text = "Search skills or motifs"
	search.clear_button_enabled = true
	search.position = Vector2(0,54)
	search.size = Vector2(256,38)
	for key in ["normal","focus"]:
		var background := frame(PANEL,GOLD if key == "focus" else EDGE)
		background.content_margin_left = 10
		search.add_theme_stylebox_override(key,background)
	top.add_child(search)
	search.text_changed.connect(func(_text): _filter())
	search.text_submitted.connect(func(_text): search.release_focus())
	effect_filter = _picker(top,268,162,EFFECTS)
	var professions := ["All professions","Shared","Enemy"]
	for profession in CATALOG.professions:
		professions.append(profession.title)
	profession_filter = _picker(top,442,186,professions)
	timing_filter = _picker(top,640,176,["All activations","Weapon","Spell","Instant"])
	target_filter = _picker(top,828,168,["All targets","Foes","Allies","Self","Multi-target","Rear"])
	for picker in [effect_filter,profession_filter,timing_filter,target_filter]:
		picker.position.y = 54
		picker.item_selected.connect(_filter)
	match_count = caption(top,"%d skills" % skills.size(),Rect2(1008,54,100,38),MINT)
	match_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button(top,"Clear","Clear filters",Rect2(1120,54,112,38),_clear_filters)
	empty = caption(self,"No matching skills. Try clearing filters.",Rect2(0,0,600,56),IVORY,22)
	empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	empty.hide()


func _clear_filters() -> void:
	search.clear()
	for picker in [effect_filter,profession_filter,timing_filter,target_filter]:
		picker.select(0)
	_filter()


func _has_effect(skill: SkillDefinition, visual: SkillVisual, category: String) -> bool:
	match category:
		"All effects": return true
		"Projectile": return visual.projectile != null
		"Status": return skill.relationships().has(&"produces")
	for effect in skill.all_effects():
		match category:
			"Damage":
				if GameplayTag.DAMAGE in effect.gameplay_tags(): return true
			"Healing":
				if GameplayTag.HEALING in effect.gameplay_tags(): return true
			"Protection":
				if effect is ProtectionEffect or effect is GuardEffect: return true
			"Interrupt":
				if effect is InterruptActivationEffect: return true
			"Cleanse":
				if effect is CleanseEffect: return true
		if effect is ApplyStatusEffect:
			if category == "Stance" and effect.status.category == StatusDefinition.Category.STANCE: return true
			for behavior in effect.status.behaviors:
				if category == "Healing" and behavior is Regeneration: return true
				if category == "Protection" and behavior is MitigationBehavior: return true
	return false


func _matches(skill: SkillDefinition) -> bool:
	if timing_filter.selected and skill.timing != timing_filter.selected-1:
		return false
	var pattern := skill.targeting.pattern
	match target_filter.selected:
		1: if skill.targets_ally: return false
		2: if not skill.targets_ally or pattern == TargetSelector.Pattern.SELF: return false
		3: if pattern != TargetSelector.Pattern.SELF: return false
		4: if pattern not in [TargetSelector.Pattern.ALL,TargetSelector.Pattern.REAR]: return false
		5: if pattern != TargetSelector.Pattern.REAR: return false
	var caster := _caster(skill)
	var shared := not skill.profession and (_same(skill,preload("res://content/skills/basic_attack.tres")) or CATALOG.collectibles.any(func(rule): return _same(skill,rule.skill)))
	match profession_filter.selected:
		0: pass
		1: if not shared: return false
		2: if skill.profession or shared: return false
		_: if skill.profession != CATALOG.professions[profession_filter.selected-3]: return false
	var visual := SkillVisual.for_skill(skill,caster)
	if not _has_effect(skill,visual,EFFECTS[effect_filter.selected]):
		return false
	if search.text.strip_edges().is_empty():
		return true
	var summary := "%s %s %s" % [skill.id,visual.motif,Library.Content.summary(skill,null)]
	return Library.matches(skill,summary,search.text,Library.Filter.ALL)


func _filter(_index := 0) -> void:
	var current := skills[skill_picker.selected] if not skills.is_empty() else action.skill
	skills.assign(pool.filter(_matches))
	skills.sort_custom(func(a,b): return a.title < b.title)
	skill_picker.clear()
	for skill in skills:
		skill_picker.add_item(skill.title)
	match_count.text = "%d / %d" % [skills.size(),pool.size()]
	previous.disabled = skills.size() < 2
	next.disabled = previous.disabled
	empty.visible = skills.is_empty()
	stage.visible = not empty.visible
	bar.visible = stage.visible
	for picker in [skill_picker,mode,level_picker]:
		picker.disabled = empty.visible
	if empty.visible:
		skill_picker.text = "No matches"
		view.feedback.stop_combat()
		return
	skill_picker.select(maxi(0,skills.find(current)))
	cycle_start = skill_picker.selected
	if skills[skill_picker.selected] != current:
		scenario.select(0)
		_play()


func _cycle(direction: int) -> void:
	if skills.size() > 1:
		scenario.select(0)
		skill_picker.select(posmod(skill_picker.selected+direction,skills.size()))
		_play()


func _same(skill: SkillDefinition, original: SkillDefinition) -> bool:
	return skill == original or (skill == draft and original != null and original.id == skill.id)


func _caster(skill: SkillDefinition) -> CombatantDefinition:
	if _same(skill,preload("res://content/skills/basic_attack.tres")):
		return preload("res://content/units/warrior.tres")
	for unit in CATALOG.units:
		for rule in unit.priorities:
			if _same(skill,rule.skill):
				return unit
	for unit in CATALOG.units:
		if unit.primary == skill.profession and (not skill.weapon or unit.equipment == skill.weapon):
			return unit
	return preload("res://content/units/warrior.tres")


func _toggle_cycle(enabled: bool) -> void:
	cycle_start = skill_picker.selected
	if enabled and elapsed >= _end_tick():
		_play()


func _play(_index := 0) -> void:
	cycle_start = skill_picker.selected
	_preview()


func _end_tick() -> int:
	if scenario.selected: return 12 * BattleState.HZ
	return maxi(draft_end,action.due + (10 * BattleState.HZ if simulation else 70))

func _prepare(skill: SkillDefinition, actor: CombatantState, target: CombatantState, duration: float) -> void:
	for effect in skill.occurrences():
		if effect is InterruptActivationEffect:
			target.action = ActiveAction.new(SkillSlotState.new(preload("res://content/skills/charged_attack.tres")),actor.id,0,duration+1)
			target.action.activation_id = -1
		if effect is CleanseEffect:
			for status in CATALOG.statuses:
				if status.category == effect.category and status.duration > duration:
					target.apply_status(status,actor.id,1)
					break
		if simulation and effect is DamageEffect and effect.bonus_status:
			target.apply_status(effect.bonus_status,actor.id)

func _simulate(skill: SkillDefinition, at_impact: bool) -> void:
	var encounter := EncounterDefinition.new()
	var unit := _caster(skill).duplicate() as CombatantDefinition
	if skill.weapon: unit.weapon = skill.weapon
	var rule := SkillRule.new()
	rule.skill = skill
	unit.priorities = [rule]
	unit.passive = null
	# A solo preview may lack capacity bonuses supplied by a normal build.
	unit.max_adrenaline = maxi(unit.max_adrenaline,skill.adrenaline_cost)
	encounter.party.append(unit)
	var dummy := preload("res://content/units/warden.tres")
	if skill.targets_ally: encounter.party.append(dummy)
	for i in 3: encounter.enemies.append(dummy)
	simulation = BattleSimulation.new(encounter,PreviewPolicy.new())
	state = simulation.state
	events = simulation.events
	var actor := state.units[0]
	actor.health = ceili(actor.max_health*0.5)
	actor.adrenaline = actor.max_adrenaline
	var slot := actor.loadout.slots[0]
	var target := skill.targeting.anchor(actor,state,1 if skill.targets_ally else state.party_size+1,skill.targets_ally)
	var duration := actor.activation_time(skill)
	for id in skill.targeting.collect(state,actor,target,skill.targets_ally):
		var recipient := state.units[id]
		if skill.targets_ally: recipient.health = ceili(recipient.max_health*0.4)
		_prepare(skill,actor,recipient,duration)
	var route: Array[EncounterDefinition] = [encounter]
	view.set_stage(0,route,levels[level_picker.selected])
	view.bind(state)
	action = ActiveAction.new(slot,target.id,0,duration)
	_components()
	if not simulation.start(actor,slot,target):
		readout.text = ActionRules.rejection(actor,slot,target)
		_set_paused(true)
		resolved = false
		return
	if actor.action: action = actor.action
	elapsed = action.due if at_impact else 0
	_set_paused(at_impact)
	_layers_changed()

func _stress(at_impact: bool) -> void:
	var encounter := cases.build(scenario.selected-1)
	simulation = BattleSimulation.new(encounter,cases.policy())
	state = simulation.state
	cases.prepare(state)
	events = simulation.events
	var route: Array[EncounterDefinition] = [encounter]
	view.set_stage(0,route,levels[level_picker.selected])
	view.bind(state)
	var slot := state.units[0].loadout.slots[0]
	action = ActiveAction.new(slot,state.party_size,0,state.units[0].activation_time(slot.definition))
	elapsed = 0
	resolved = false
	_components()
	_set_paused(at_impact)
	if at_impact: _next_contact()
	else: _layers_changed()


func _next_contact() -> void:
	_set_paused(true)
	while state.tick < _end_tick() and not state.outcome:
		var cursor := events.size()
		simulation.step()
		for i in range(cursor,events.size()):
			if events[i].kind in [BattleEvent.HIT,BattleEvent.HEAL,BattleEvent.PERIODIC_DAMAGE,BattleEvent.PROTECT]:
				elapsed = state.tick
				_refresh()
				return
	elapsed = _end_tick()
	_refresh()


func _preview(at_impact := false) -> void:
	draft_end = 0
	# A fresh preview owns its combat voices and event cursor, as on battle restart.
	view.feedback.stop_combat()
	events = []
	simulation = null
	if scenario.selected:
		_stress(at_impact)
		return
	var skill := skills[skill_picker.selected]
	if mode.selected == Mode.SIMULATION:
		_simulate(skill,at_impact)
		return
	var encounter := EncounterDefinition.new()
	var caster := _caster(skill)
	if skill == draft:
		# Bind the draft and its status dependencies before the dispatcher indexes the loadout.
		caster = caster.duplicate()
		if _same(skill,caster.basic_attack):
			caster.basic_attack = draft
		else:
			var rule := SkillRule.new()
			rule.skill = draft
			caster.priorities = [rule]
	encounter.party.append(caster)
	for i in (3 if mode.selected == Mode.TRIPLE else 1):
		encounter.enemies.append(preload("res://content/units/warden.tres"))
	state = BattleState.new(encounter)
	var actor := state.units[0]
	actor.health = ceili(actor.max_health*0.5)
	var duration := 0.0 if skill.timing == SkillDefinition.Timing.INSTANT else actor.activation_time(skill)
	action = ActiveAction.new(SkillSlotState.new(skill),1,0,duration)
	for i in range(2,state.units.size()):
		action.target_ids.append(i)
	for id in action.target_ids:
		var target := state.units[id]
		if skill.targets_ally:
			target.health = ceili(target.max_health*0.4)
		_prepare(skill,actor,target,duration)
	if GameplayTag.STANCE in skill.gameplay_tags():
		action.target_id = actor.id
		action.target_ids = [actor.id]
	if action.due > 0:
		actor.action = action
		if not at_impact:
			events.append(BattleEvent.new(action.started,actor.id,action.target_id,skill.title,BattleEvent.START,skill.id))
	var route: Array[EncounterDefinition] = [encounter]
	view.set_stage(0,route,levels[level_picker.selected])
	view.bind(state)
	field.styles[0][skill.id] = SkillVisual.for_skill(skill,actor.definition)
	field.profiles[0][skill.id] = skill.visual
	_components()
	elapsed = action.due if at_impact else 0
	resolved = false
	_set_paused(at_impact)
	_layers_changed()


# Use the authored effects without AI, costs or target restrictions. Support
# skills can be inspected on the same stationary dummy as offensive skills.
func _resolve() -> void:
	resolved = true
	var actor := state.units[0]
	actor.action = null
	var skill := action.skill
	for id in action.target_ids:
		var context := EffectContext.new(action.due,actor,state.units[id],skill,events)
		for effect in skill.effects:
			effect.resolve(context)
			if not context.target_alive():
				break
	if mode.selected in [Mode.ENEMY_DEATH,Mode.HERO_DEATH]:
		var victim := 0 if mode.selected == Mode.HERO_DEATH else 1
		if state.units[victim].health > 0:
			state.units[victim].health = 0
			events.append(BattleEvent.new(action.due,0,victim,skill.title,BattleEvent.DEFEAT,skill.id))


func _refresh() -> void:
	if simulation:
		while state.tick < int(elapsed) and state.outcome.is_empty(): simulation.step()
		resolved = state.tick >= action.due
	else:
		state.tick = int(elapsed)
		if not resolved and state.tick >= action.due: _resolve()
	for card in view.cards:
		card.show_flash = flash.button_pressed
		card.show_numbers = numbers.button_pressed
	view.refresh(events,false)
	# A workbench cue can start after the normal single-shot loop has ended.
	if draft and action.skill == draft and not simulation:
		for pulse in field.pulses: draft_end = maxi(draft_end,pulse.start + pulse.lifetime)
	if scenario.selected:
		progress.value = 100.0*elapsed/_end_tick()
		view.position = -arena.position*view.scale
		readout.text = "%s    ·    Tick %d    ·    %d casts    ·    %d paths    ·    %d impacts    ·    %d lights" % [
			scenario.get_item_text(scenario.selected),state.tick,field.charges.size(),field.shots.size(),field.pulses.size(),field.lit]
		return
	var age := state.tick-action.due
	var offset := Vector2.ZERO
	if shake.button_pressed and age >= 0 and age < 14:
		offset = Vector2(cos(age*2.6),sin(age*1.9))*7*(1.0-age/14.0)
	view.position = (offset-arena.position)*view.scale
	progress.value = 100.0*elapsed/(_end_tick())
	var phase := "Impact" if resolved else ("Flight" if field.shots else "Wind-up")
	if age >= 49 and elapsed >= draft_end:
		phase = "Complete"
	var visual: SkillVisual = field.styles[0][action.skill.id]
	readout.text = "%s   ·   %s   /   %s      %s   ·   Tick %d   ·   Impact at %d" % [
		state.units[0].display_name, action.skill.title, visual.motif,phase,state.tick,action.due]


func _set_paused(value: bool) -> void:
	paused = value
	view.charge_player.stream_paused = paused
	pause.text = "Resume" if paused else "Pause"


func _pause() -> void:
	if elapsed >= _end_tick():
		_play()
	else:
		_set_paused(not paused)


func _impact() -> void:
	if scenario.selected:
		_next_contact()
		return
	if resolved:
		cycle_start = skill_picker.selected
		_preview(true)
		return
	_set_paused(true)
	elapsed = action.due
	_refresh()


func _step() -> void:
	if elapsed >= _end_tick():
		_play()
	_set_paused(true)
	elapsed = floorf(elapsed)+1
	_refresh()


func _process(delta: float) -> void:
	if paused or skills.is_empty():
		return
	elapsed = minf(elapsed+delta*BattleState.HZ*SPEEDS[speed.selected],_end_tick())
	_refresh()
	if elapsed >= _end_tick():
		if auto_cycle.button_pressed and not scenario.selected:
			# A pass visits every match even when playback starts mid-list.
			var following := (skill_picker.selected+1) % skills.size()
			if following == cycle_start and not loop.button_pressed:
				_set_paused(true)
				return
			skill_picker.select(following)
			_preview()
		elif loop.button_pressed:
			_play()
		else:
			_set_paused(true)


func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if search.has_focus():
		if event.keycode == KEY_ESCAPE:
			search.release_focus()
			get_viewport().set_input_as_handled()
		return
	if diagnostics.visible and event.keycode == KEY_ESCAPE:
		diagnostics.hide()
		get_viewport().set_input_as_handled()
		return
	if skills.is_empty() and event.keycode != KEY_ESCAPE:
		return
	match event.keycode:
		KEY_BRACKETLEFT: _cycle(-1)
		KEY_BRACKETRIGHT: _cycle(1)
		KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			closed.emit()
			return
		KEY_SPACE: _pause()
		KEY_R: _play()
		KEY_PERIOD: _step()
		_: return
	get_viewport().set_input_as_handled()
