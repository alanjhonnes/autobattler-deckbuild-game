extends Control

## Combat is the clock and the source of truth. A wind-up exists only while
## the action is live. Only a recorded resolution can leave an impact behind.
const Visual = preload("res://combat/view/skill_visual.gd")
const MAX_LIGHTS := 8
const MAX_TAIL := 42
const REVIVAL_SECONDS := 1.1
const SOUL := Color("bc9aff")
const RETURN_LIGHT := Color("73ffcc")
const PERIODIC = preload("res://content/vfx/impact/periodic.tres")
const HEALING = preload("res://content/vfx/impact/healing.tres")
const STATUS = preload("res://content/vfx/impact/status.tres")
const CONTACT = preload("res://content/vfx/impact/cut.tres")
const Phase = VisualEffectContext.Phase
const Layer = VisualComponent.Layer
var runtime := VisualEffectRuntime.new()
var dispatcher := preload("res://combat/view/vfx/visual_effect_dispatcher.gd").new()
var audio_cues: Array[Visual.Cue] = []
var persistent: Array[VisualEffectContext] = []
var _dirty := true
var _last_tick := -1.0
var _last_focus := -1
var _last_lighting := -1.0
var _end := MAX_TAIL
var _warnings := {}
var _contacts := {}
var _details: Array[VisualEffectContext] = []
var _revisions := PackedInt32Array()
var _frames := 0
var _last_outcome := ""

var final_point := Vector2.ZERO
var final_progress := 1.
var final_boss := false

func finishing_blow(target: int, boss: bool) -> void:
	final_point = cards[target].actor.chest()
	final_boss = boss
	set_finish_progress(0.)

func set_finish_progress(progress: float) -> void:
	final_progress = progress
	$Bursts.queue_redraw()

var state: BattleState
var cards: Array[Control]
var arena: SubViewportContainer
var styles: Array[Dictionary] = dispatcher.styles
var profiles: Array[Dictionary] = dispatcher.profiles
var pulses: Array[VisualEffectContext] = []
var reviving: Array[Control] = []
var revival_age := 0.0
var charges: Array[VisualEffectContext] = []
var shots: Array[VisualEffectContext] = []
var lights: Array[PointLight2D] = []
var lit := 0
var clock := 0.0
var tail := 0.0
var walking := false
var previous_clock := 0.0
var time_offset := 0.0:
	set(value):
		if value != time_offset: _dirty = true
		time_offset = value
var effect_scale := 1.0
var light_strength := 1.0


func _ready() -> void:
	for layer in [$Ambient,$Ground,$Near,$Projectiles,$Bursts]: layer.runtime = runtime
	$Ambient.draw.connect(_ambient)
	$Near.draw.connect(_near)
	$Ground.draw.connect(_under)
	$Projectiles.draw.connect(_projectiles)
	$Bursts.draw.connect(_over)


func set_layers(off: PackedStringArray) -> void:
	runtime.disabled = off
	for card in cards:
		card.show_numbers = "numbers" not in off
		card.get_node("Overlay").visible = "overlays" not in off
	_dirty = true


func diagnostics() -> Dictionary:
	return {"created":runtime.allocated,"reused":runtime.reused,"trails":runtime.trails,
		"particles":runtime.particles,"suppressed":runtime.suppressed,"detailed":runtime.impacts,
		"persistent":persistent.size(),"frames":_frames}


func bind(battle: BattleState, views: Array[Control], stage: SubViewportContainer) -> void:
	state = battle
	cards = views
	arena = stage
	$Foreground.texture = arena.foreground.get_texture()
	$Foreground.material = arena.material
	dispatcher.bind(state)
	audio_cues.clear()
	for items in [pulses,charges,shots,persistent]: runtime.clear(items)
	for light in lights: light.hide()
	for lamp in arena.lights: lamp.hide()
	lit = 0
	_revisions.resize(state.units.size())
	_revisions.fill(-1)
	_dirty = true
	_frames = 0
	_end = MAX_TAIL
	final_progress = 1.
	reviving.clear()
	revival_age = 0.0
	previous_clock = clock
	time_offset = 0
	tail = 0
	walking = false

func revive(fallen: Array[String]) -> void:
	for i in state.party_size:
		var hero := state.units[i]
		if hero.health > 0 and String(hero.definition.instance_id) in fallen:
			reviving.append(cards[i])


func react(event: BattleEvent) -> void:
	audio_cues.clear()
	if event.kind in [BattleEvent.START,BattleEvent.CANCEL,BattleEvent.CONSUME,BattleEvent.END]: _dirty = true
	dispatcher.dispatch(event,self)


func contact(event: BattleEvent, style: SkillVisual, anchor: int, source: int, delay: int) -> void:
	if anchor < 0 or anchor >= cards.size(): return
	var p := runtime.take(Phase.CONTACT)
	p.event = event
	p.key = event.activation_id
	p.start = event.tick+delay
	p.foot = cards[anchor].anchor
	p.point = cards[anchor].actor.chest()
	p.tip = cards[anchor].actor.weapon_tip()
	p.grip = cards[anchor].actor.weapon_grip()
	for id in event.contributors:
		if id >= 0 and id < cards.size(): p.targets.append(cards[id].actor.chest())
	p.source = cards[source].actor.chest() if source >= 0 and source < cards.size() else p.point
	p.target = cards[event.target_id].actor.chest() if event.target_id >= 0 else p.point
	p.original = cards[event.anchor_id].actor.chest() if event.anchor_id >= 0 else p.target
	if event.transfer_source >= 0: p.source = cards[event.transfer_source].actor.chest()
	p.duration = 28 if event.bonus or event.kind != BattleEvent.HIT else 19
	if style and style.impact:
		p.colors(style)
		p.profile = style.impact
	elif event.kind == BattleEvent.PERIODIC_DAMAGE:
		p.profile = PERIODIC
		p.duration = 17
		p.tint = event.status_tint if event.status_icon else Color("aeed68")
	elif event.kind == BattleEvent.HEAL:
		p.profile = HEALING
		p.tint = RETURN_LIGHT
	elif event.kind == BattleEvent.HIT:
		p.profile = CONTACT
		p.tint = Color("adeaff")
	else:
		p.profile = STATUS
		p.tint = Color("ffd578")
	if event.kind == BattleEvent.DEFEAT:
		p.profile = null
		p.duration = MAX_TAIL
	elif event.origin == BattleEvent.Origin.SKILL:
		dispatcher.attach(p,p.key)
	if p.profile:
		if p.profile.seconds: p.duration = maxi(1,BattleState.ticks(p.profile.seconds))
		if p.profile.overlap_offset:
			var overlap := 0
			for other in pulses:
				if other.start == p.start and other.event.target_id == anchor and other.profile == p.profile:
					overlap += 1
			p.point += p.profile.overlap_offset * ceilf(overlap*.5) * (1 if overlap%2 else -1)
	p.lifetime = p.profile.lifetime(p.duration) if p.profile else p.duration
	for extra in p.overlays:
		if extra.impact: p.lifetime = maxi(p.lifetime,extra.impact.lifetime(p.duration))
	if p.start+p.lifetime <= state.tick:
		runtime.release(p)
		return
	_end = maxi(_end,p.start+p.lifetime-state.tick)
	pulses.append(p)
	_dirty = true


func walk(progress: float, elapsed: float) -> void:
	walking = progress < 1.0
	# Continue the weather from the last scene while combat waits at tick zero.
	time_offset = previous_clock + elapsed
	revival_age = elapsed / REVIVAL_SECONDS
	_frame(0)


func finish(seconds: float) -> void:
	if tail < _end:
		tail = minf(_end,tail + seconds*BattleState.HZ)
		_frame(state.tick + tail)


func refresh() -> void:
	if walking: return
	var tick := state.tick+tail
	if (not _dirty and tick == _last_tick and state.focus_id == _last_focus and state.outcome == _last_outcome
		and runtime.art_scale == effect_scale and light_strength == _last_lighting):
		var changed := false
		for unit in state.units:
			if unit.stats.revision != _revisions[unit.id]:
				changed = true
				break
		if not changed: return
	_frame(tick)


func _frame(tick: float) -> void:
	_dirty = false
	_frames += 1
	_last_tick = tick
	_last_focus = state.focus_id
	_last_outcome = state.outcome
	_last_lighting = light_strength
	clock = time_offset + tick / BattleState.HZ
	runtime.begin(clock,effect_scale)
	runtime.clear(charges)
	runtime.clear(shots)
	runtime.clear(persistent)
	lit = 0
	var combat := "combat" not in runtime.disabled
	if not walking: revival_age = maxf(revival_age,tick / BattleState.HZ / REVIVAL_SECONDS)
	for i in range(reviving.size()-1,-1,-1):
		var card := reviving[i]
		if revival_age >= 1.0 or not card.unit.health:
			reviving.remove_at(i)
		elif combat:
			runtime.offer(card.actor.chest(),card.actor.position,RETURN_LIGHT,1.6*sin(PI*revival_age),225,3,0)
	_contacts.clear()
	_details.clear()
	for i in range(pulses.size()-1,-1,-1):
		var p := pulses[i]
		p.elapsed = tick-p.start
		p.age = p.elapsed/p.duration
		if p.elapsed >= p.lifetime:
			runtime.release(p)
			pulses.remove_at(i)
		elif combat and p.elapsed >= 0:
			if p.event.kind == BattleEvent.DEFEAT:
				if p.event.target_id < state.party_size: runtime.offer(p.point,p.foot,SOUL,1.3*(1.0-p.age),195,3,0)
				continue
			p.simple = true
			_details.append(p)
	# Sort only on saturation. The tie break is event order, including
	# several hits at the same activation and tick.
	if _details.size() > mini(runtime.budget.impacts,runtime.budget.overlap_threshold):
		for tier in range(VisualComponent.Priority.CRITICAL,-1,-1):
			for p in _details:
				var priority := p.profile.priority if p.profile else VisualComponent.Priority.NORMAL
				if priority == tier and not _contacts.has(p.point):
					_detail(p)
					_contacts[p.point] = true
				if runtime.impacts >= runtime.budget.impacts: break
			if runtime.impacts >= runtime.budget.impacts: break
	else:
		for p in _details: _detail(p)
	for p in _details:
		if p.initial_impacts < 0: p.initial_impacts = runtime.impacts
	_details.clear()
	for unit in state.units:
		_revisions[unit.id] = unit.stats.revision
		if cards[unit.id].actor.draw_bow: cards[unit.id].actor.draw_bow = 0
		if walking or state.outcome or not unit.health: continue
		if unit.action: _charge(unit)
		if not combat: continue
		for stack in unit.statuses:
			var visual := stack.definition.visual
			if visual and visual.persistent: _aura(cards[unit.id],stack,visual)
	dispatcher.prune(state)
	for i in runtime.lit:
		var lamp := runtime.lamps[i]
		_light(lamp.point,lamp.foot,lamp.tint,lamp.energy,lamp.radius)
	for i in range(lit,lights.size()): lights[i].visible = false
	arena.present(clock,lit)
	redraw_layers()


func _detail(p: VisualEffectContext) -> void:
	if runtime.impacts >= runtime.budget.impacts: return
	p.simple = false
	runtime.impacts += 1
	runtime.prepare(p)


func redraw_layers() -> void:
	for layer in [$Ambient,$Ground,$Near,$Projectiles,$Bursts]: layer.queue_redraw()


func _aura(card: Control, stack: StatusInstance, style: SkillVisual) -> void:
	var ctx := runtime.take(Phase.PERSISTENT)
	ctx.colors(style)
	ctx.profile = style.persistent
	ctx.key = stack.version
	ctx.elapsed = stack.elapsed
	ctx.looping = true
	ctx.duration = BattleState.ticks(ctx.profile.seconds if ctx.profile.seconds else 1.0)
	ctx.foot = card.actor.position
	ctx.point = card.actor.chest()
	ctx.tip = card.actor.weapon_tip()
	ctx.grip = card.actor.weapon_grip()
	ctx.strength = clampf(card.actor.swing,0,1)
	ctx.target = ctx.point
	ctx.original = ctx.point
	ctx.source = cards[stack.source_id].actor.chest() if stack.source_id >= 0 else ctx.point
	if stack is EmpowermentState: ctx.uses = stack.uses
	persistent.append(ctx)
	runtime.prepare(ctx)


func _charge(unit: CombatantState) -> void:
	var action := unit.action
	var style := Visual.for_skill(action.skill,unit.definition)
	if not style: return
	var duration := maxi(1,action.due-action.started)
	var left := action.due-state.tick
	var c := runtime.take(Phase.CAST)
	c.colors(style)
	c.profile = style.casting
	c.duration = duration
	c.elapsed = duration-left
	c.key = action.activation_id
	c.source = cards[unit.id].actor.chest()
	c.original = cards[action.target_id].actor.chest()
	c.target = c.original
	dispatcher.attach(c,c.key)
	c.foot = cards[unit.id].actor.position
	c.progress = clampf(1.0-float(left)/duration,0,1)
	c.warning = unit.hostile and action.skill.timing == SkillDefinition.Timing.CAST
	var cast := action.skill.timing == SkillDefinition.Timing.CAST
	c.casting = cast
	var travel_ticks := style.projectile.flight_ticks(duration) if style.projectile else 0
	var flying := travel_ticks > 0 and left <= travel_ticks
	c.strength = smoothstep(0,.33,c.progress) * (.65+.35*c.progress) if cast else 1.0-smoothstep(0,17,left-travel_ticks)
	if flying:
		c.strength *= smoothstep(0,1,float(left)/travel_ticks)
	elif cards[unit.id].actor.weapon and cards[unit.id].actor.weapon.shape == WeaponDefinition.Shape.BOW:
		cards[unit.id].actor.draw_bow = smoothstep(0,.75,c.progress)
	c.tip = cards[unit.id].actor.weapon_tip()
	c.grip = cards[unit.id].actor.weapon_grip()
	c.point = c.tip
	for id in action.target_ids:
		if state.units[id].health <= 0:
			continue
		var foot: Vector2 = cards[id].actor.position
		c.targets.append(foot)
		if flying and "projectiles" not in runtime.disabled and "combat" not in runtime.disabled:
			var point: Vector2 = cards[id].actor.chest()
			_shoot(c,foot,point,travel_ticks,left)
	if c.targets.is_empty():
		runtime.release(c)
		return
	c.simple = charges.size() >= runtime.budget.charges or "combat" in runtime.disabled
	charges.append(c)
	runtime.prepare(c)


func _shoot(c: VisualEffectContext, destination: Vector2, point: Vector2, duration: int, left: int) -> void:
	var shot := runtime.take(Phase.FLIGHT)
	shot.colors(c.style)
	var path := c.style.projectile
	shot.profile = path
	shot.key = c.key
	shot.duration = duration
	shot.elapsed = duration-left
	shot.progress = shot.elapsed/duration
	shot.tip = c.tip
	shot.source = c.source
	shot.original = c.original
	shot.target = point
	shot.foot = destination
	if not c.overlays.is_empty(): shot.overlays.assign(c.overlays)
	shot.simple = shots.size() >= mini(runtime.budget.paths,runtime.budget.trails)
	if not shot.simple: runtime.trails += 1
	var samples := 2 if shot.simple else path.samples
	if shot.trail.size() != samples: shot.trail.resize(samples)
	path.trace(shot,shot.progress,not shot.simple)
	shot.foot = c.foot.lerp(destination,shot.progress)
	shots.append(shot)
	runtime.prepare(shot)


func _light(point: Vector2, foot: Vector2, tint: Color, power: float, radius: float) -> void:
	power *= light_strength
	if power < .015 or lit == MAX_LIGHTS:
		return
	arena.illuminate(lit,point,foot,tint,radius,power)
	# A matching soft light reaches only the cutouts, never the UI or the
	# already-lit viewport. Reuse both lights across casts and restarts.
	if lit == lights.size():
		var light := PointLight2D.new()
		light.texture = $Bursts.halo
		light.range_item_cull_mask = 2
		add_child(light)
		lights.append(light)
	var source := lights[lit]
	source.position = point + $Actors.position
	source.texture_scale = radius*2.0/source.texture.get_width()
	source.color = tint
	source.energy = power*.43
	source.visible = true
	lit += 1


func _ambient() -> void:
	if not arena or "ambient" in runtime.disabled: return
	arena.world.draw_ambient($Ambient,clock)
	$Ambient.motes(clock,arena.distance,arena.level,arena.world.bank_offset)


func _near() -> void:
	if arena and "ambient" not in runtime.disabled: arena.world.draw_foreground($Near,clock)


func _under() -> void:
	if "combat" in runtime.disabled: return
	for card in cards:
		if card.unit.health > 0:
			$Ground.footing(card.actor.position,card.buff_tint,card.ailment_tint,card.focused,card.grid)
	_warnings.clear()
	for c in charges:
		if c.warning and not runtime.solo: $Ground.warning(c,_warnings)
		if not c.simple: $Ground.paint(c,Layer.GROUND)
	for group in [persistent,pulses,shots]:
		for ctx in group:
			if not ctx.simple and ctx.elapsed >= 0: $Ground.paint(ctx,Layer.GROUND)
	for card in reviving: $Ground.revival_circle(card.actor.position,revival_age,RETURN_LIGHT)


func _projectiles() -> void:
	for shot in shots:
		if shot.simple:
			if not runtime.solo:
				$Projectiles.glow(shot.point,19,shot.tint,.93)
				$Projectiles.glow(shot.point,7,Color.WHITE,.95)
		else:
			$Projectiles.paint(shot,Layer.FOREGROUND)


func _over() -> void:
	if "combat" in runtime.disabled: return
	for ctx in persistent: $Bursts.paint(ctx,Layer.FOREGROUND)
	for c in charges:
		if not c.simple: $Bursts.paint(c,Layer.FOREGROUND)
	for p in pulses:
		if p.elapsed < 0: continue
		if p.event.kind == BattleEvent.DEFEAT:
			if p.event.target_id < state.party_size: $Bursts.soul(p.point,p.age,SOUL)
			else: $Bursts.defeat(p.point,p.age)
		elif p.simple:
			if not runtime.solo: $Bursts.simple_contact(p,_contacts.has(p.point))
		else:
			$Bursts.paint(p,Layer.FOREGROUND)
			if p.event.blocked > 0 and not runtime.solo:
				var dir := 1 if p.event.actor_id < p.event.target_id else -1
				$Bursts._shield(p.point-Vector2(dir*49,0),24,$Bursts.ICE if p.event.guard_used else $Bursts.GOLD,1-smoothstep(.42,1,p.age))
	for card in reviving:
		$Bursts.soul(card.actor.chest(),revival_age,RETURN_LIGHT,true)
	if final_progress < 1.:
		$Bursts.finisher(final_point,final_progress,final_boss)
