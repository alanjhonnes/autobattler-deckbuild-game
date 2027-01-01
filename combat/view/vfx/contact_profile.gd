@tool
extends RefCounted

## A cue with no authored impact uses the same fallback as a normal contact.
const MAX_TAIL := 42
const RETURN_LIGHT := Color("73ffcc")
const PERIODIC = preload("res://content/vfx/impact/periodic.tres")
const HEALING = preload("res://content/vfx/impact/healing.tres")
const STATUS = preload("res://content/vfx/impact/status.tres")
const CONTACT = preload("res://content/vfx/impact/cut.tres")

static func configure(p: VisualEffectContext, style: SkillVisual) -> void:
	var event := p.event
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
	if p.profile and p.profile.seconds: p.duration = maxi(1,BattleState.ticks(p.profile.seconds))
