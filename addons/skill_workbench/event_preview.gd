@tool
extends "res://combat/view/vfx/visual_effect_dispatcher.gd"

## One isolated dispatch per preview rebuild. Seeking never replays a cue.
const ContactProfile = preload("res://combat/view/vfx/contact_profile.gd")
const Condition = Cue.Condition
const CASES := ["First event", "Same event again", "Another recipient", "Next tick", "New application", "New activation"]
const FEET := [Vector2(140,408),Vector2(490,390),Vector2(315,420),Vector2(212,284),Vector2(420,270)]
var state: BattleState
var audio_cues: Array[Cue] = []
var accepted: Array[Cue] = []
var pulses: Array[VisualEffectContext] = []
var starts := {}
var length := 0
var sample: BattleEvent
var pending: Cue

func build(data: SkillVisual, selected: int, variant: int) -> void:
	if not data or data.validate() or data.cues.is_empty(): return
	var cue := data.cues[maxi(0,selected)]
	sample = BattleEvent.new(0,0,1,"Sample",cue.event,&"sample")
	sample.activation_id = 1
	sample.application_owner_id = 1
	sample.application_version = 1
	sample.anchor_id = 2
	sample.origin_id = 3
	sample.reaction_owner_id = 4
	sample.status_id = &"sample_status"
	sample.amount = 12
	sample.bonus = 4 if Condition.BONUS in cue.conditions else 0
	sample.lethal = Condition.LETHAL in cue.conditions
	sample.missed = Condition.MISSED in cue.conditions
	sample.applied = Condition.REJECTED not in cue.conditions
	sample.refreshed = Condition.REFRESHED in cue.conditions
	sample.interrupted_id = 1 if Condition.INTERRUPTED in cue.conditions else 0
	sample.blocked = 5 if Condition.BLOCKED in cue.conditions or Condition.ABSORBED in cue.conditions else 0
	sample.landed = not sample.missed and Condition.BLOCKED not in cue.conditions
	if not sample.landed: sample.amount = 0
	# Route a synthetic skill event directly to the active authoring profile.
	profiles.append({sample.skill_id:data})
	styles.append(profiles[0])
	bindings.append({})
	if variant:
		dispatch(sample,self)
		pulses.clear()
		audio_cues.clear()
		accepted.clear()
		starts.clear()
		length = 0
		match variant:
			2:
				sample.target_id = 2
				sample.application_owner_id = 2
			3: sample.tick += 1
			4: sample.application_version += 1
			5: sample.activation_id += 1
	dispatch(sample,self)
	length = maxi(length,30)

func fired(index: int) -> bool:
	var projected: SkillVisual = profiles[0][sample.skill_id]
	return projected.cues[index] in accepted

func _accept(event: BattleEvent, cue: Cue) -> bool:
	if not super._accept(event,cue): return false
	accepted.append(cue)
	if cue.visual: pending = cue
	return true

func contact(event: BattleEvent, data: SkillVisual, anchor: int, source: int, delay: int) -> void:
	var p := VisualEffectContext.new()
	p.phase = VisualEffectContext.Phase.CONTACT
	p.event = event
	p.start = delay
	p.key = event.activation_id
	p.foot = FEET[anchor]
	var chest := Vector2(0,-62)
	p.point = p.foot + chest
	p.source = FEET[source] + chest
	p.target = FEET[event.target_id] + chest
	p.original = FEET[event.anchor_id] + chest
	var facing := 1 if p.foot.x < 315 else -1
	p.grip = p.foot + Vector2(22*facing,-44)
	p.tip = p.grip + Vector2(38*facing,-44)
	ContactProfile.configure(p,data)
	p.lifetime = p.profile.lifetime(p.duration) if p.profile else p.duration
	if p.profile and p.profile.overlap_offset:
		var overlap := 0
		for other in pulses:
			if other.start == delay and other.profile == p.profile and other.foot == p.foot: overlap += 1
		p.point += p.profile.overlap_offset * ceilf(overlap*.5) * (1 if overlap%2 else -1)
	starts[pending] = p
	pending = null
	pulses.append(p)
	length = maxi(length,delay+p.lifetime)

func draw_at(tick: float, contexts: Array[VisualEffectContext], runtime: VisualEffectRuntime) -> void:
	for p in pulses:
		p.elapsed = tick-p.start
		if p.elapsed < 0 or p.elapsed >= p.lifetime: continue
		p.age = p.elapsed / p.duration
		contexts.append(p)
		runtime.impacts += 1
		runtime.prepare(p)
	for p in contexts: p.initial_impacts = runtime.impacts
