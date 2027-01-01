@tool
class_name VisualEffectContext
extends RefCounted

enum Phase { CAST, FLIGHT, CONTACT, PERSISTENT }
var phase: Phase
var profile: VisualPhase
var style: SkillVisual
var event: BattleEvent
var key := 0
var elapsed := 0.0
var duration := 1
var lifetime := 1
var start := 0
var age := 0.0
var looping := false
var simple := false
## Freeze density at first presentation to avoid resizing a burst mid-flight.
var initial_impacts := -1
var tint := Color.WHITE
var power := 0.0
var foot := Vector2.ZERO
var point := Vector2.ZERO
var source := Vector2.ZERO
var target := Vector2.ZERO
var original := Vector2.ZERO
var grip := Vector2.ZERO
var tip := Vector2.ZERO
var targets: Array[Vector2] = []
var progress := 0.0
var strength := 1.0
var casting := false
var warning := false
var trail := PackedVector2Array()
var uses := 0
var overlays: Array[SkillVisual] = []

func phase_for(data: SkillVisual) -> VisualPhase:
	match phase:
		Phase.CAST: return data.casting
		Phase.FLIGHT: return data.projectile
		Phase.CONTACT: return data.impact
	return data.persistent

func reset() -> void:
	profile = null
	event = null
	style = null
	targets.clear()
	overlays.clear()
	simple = false
	initial_impacts = -1
	uses = 0
	age = 0
	elapsed = 0
	strength = 1.0
	warning = false
	casting = false
	looping = false
	progress = 0.0
	power = 0.0
	tint = Color.WHITE
	duration = 1
	lifetime = 1
	start = 0
	key = 0
	foot = Vector2.ZERO
	point = Vector2.ZERO
	source = Vector2.ZERO
	target = Vector2.ZERO
	original = Vector2.ZERO
	grip = Vector2.ZERO
	tip = Vector2.ZERO

func colors(data: SkillVisual) -> void:
	style = data
	tint = data.tint
	power = data.power

func charge_strength(left: float, travel_ticks: int) -> float:
	var intensity := smoothstep(0,.33,progress) * (.65+.35*progress) if casting else 1.0-smoothstep(0,17,left-travel_ticks)
	if travel_ticks > 0 and left <= travel_ticks:
		intensity *= smoothstep(0,1,left/travel_ticks)
	return intensity

func bonus() -> bool:
	return event != null and event.bonus > 0
