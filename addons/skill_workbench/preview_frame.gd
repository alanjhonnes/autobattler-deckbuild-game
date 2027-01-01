@tool
extends RefCounted

## Sample arbitrary ticks without running a battle or accumulating simulation state.
const CUES := -2
const EventPreview = preload("event_preview.gd")
var event_preview: EventPreview
const Phase = VisualEffectContext.Phase
const SOURCE := Vector2(140, 408)
const TARGET := Vector2(490, 390)
const CHEST := Vector2(0,-62)
const SLOTS := [&"casting", &"projectile", &"impact", &"persistent"]
var runtime := VisualEffectRuntime.new()
var contexts: Array[VisualEffectContext] = []
var style: SkillVisual
var focus := -1
var activation := 0
var travel := 0
var contact := 0
var tail := 0
var period := 0
var length := 0
var casting := true
var hit := BattleEvent.new(0,0,1,"Preview",BattleEvent.HIT)

func bind(data: SkillVisual, skill: SkillDefinition, phase: int, solo: int, cue_index := -1, variant := 0) -> void:
	if event_preview:
		contexts.clear()
		event_preview = null
	else: runtime.clear(contexts)
	runtime.begin(0,1)
	runtime.solo = null
	style = data if data and data.valid_style() else null
	focus = phase
	length = 0
	if not style: return
	if focus == CUES:
		event_preview = EventPreview.new()
		event_preview.build(style,cue_index,variant)
		length = event_preview.length
		return
	if focus >= 0:
		var profile: VisualPhase = style.get(SLOTS[focus])
		if not profile: return
		if solo >= 0 and solo < profile.components.size(): runtime.solo = profile.components[solo]
	casting = skill.timing == SkillDefinition.Timing.CAST
	# Instant and weapon actions get a reference wind-up for inspecting their artwork.
	activation = BattleState.ticks(skill.cast_time) if casting and skill.cast_time_parameter and skill.cast_time > 0 else BattleState.HZ
	travel = style.projectile.flight_ticks(activation) if style.projectile else 0
	contact = BattleState.ticks(style.impact.seconds) if style.impact and style.impact.seconds else 19
	tail = style.impact.lifetime(contact) if style.impact else 0
	period = BattleState.ticks(style.persistent.seconds) if style.persistent and style.persistent.seconds else BattleState.HZ
	hit.amount = 12
	match focus:
		Phase.CAST: length = activation
		Phase.FLIGHT: length = travel
		Phase.CONTACT: length = tail
		Phase.PERSISTENT: length = style.persistent.lifetime(period)
		_:
			if not style.casting and not style.projectile: activation = 0
			length = activation + maxi(tail, style.persistent.lifetime(period) if style.persistent else 0)

func sample(tick: float) -> void:
	runtime.begin(tick / BattleState.HZ,1)
	if event_preview:
		contexts.clear()
		event_preview.draw_at(tick,contexts,runtime)
		return
	runtime.clear(contexts)
	if not length: return
	var at := clampf(tick,0,length-.001)
	if focus == Phase.FLIGHT: at += activation-travel
	if focus in [Phase.CONTACT, Phase.PERSISTENT]: at += activation
	if at < activation:
		if style.casting and focus in [-1,Phase.CAST]:
			var cast := _context(Phase.CAST,at,activation)
			cast.casting = casting
			cast.strength = cast.charge_strength(activation-at,travel)
			cast.targets.append(TARGET)
		if travel and at >= activation-travel and focus in [-1,Phase.FLIGHT]:
			var shot := _context(Phase.FLIGHT,at-activation+travel,travel)
			shot.trail.resize(style.projectile.samples)
			shot.foot = TARGET
			style.projectile.trace(shot,shot.progress,true)
			shot.foot = SOURCE.lerp(TARGET,shot.progress)
			runtime.trails += 1
	else:
		var elapsed := at-activation
		if elapsed < tail and focus in [-1,Phase.CONTACT]:
			var impact := _context(Phase.CONTACT,elapsed,contact)
			impact.event = hit
			impact.lifetime = tail
			impact.initial_impacts = 1
			runtime.impacts = 1
		if style.persistent and focus in [-1,Phase.PERSISTENT]:
			var aura := _context(Phase.PERSISTENT,elapsed,period)
			aura.looping = true
			aura.uses = 3
			aura.strength = 0
	for ctx in contexts: runtime.prepare(ctx)

func _context(phase: VisualEffectContext.Phase, elapsed: float, duration: int) -> VisualEffectContext:
	var ctx := runtime.take(phase)
	ctx.colors(style)
	ctx.profile = ctx.phase_for(style)
	ctx.duration = duration
	ctx.elapsed = elapsed
	ctx.progress = elapsed/duration
	ctx.age = ctx.progress
	ctx.source = SOURCE + CHEST
	ctx.target = TARGET + CHEST
	ctx.original = ctx.target
	var incoming := phase in [Phase.CONTACT, Phase.PERSISTENT]
	ctx.foot = TARGET if incoming else SOURCE
	ctx.grip = ctx.foot + Vector2(-22 if incoming else 22,-44)
	ctx.tip = ctx.grip + Vector2(-38 if incoming else 38,-44)
	ctx.point = ctx.target if incoming else ctx.tip
	contexts.append(ctx)
	return ctx
