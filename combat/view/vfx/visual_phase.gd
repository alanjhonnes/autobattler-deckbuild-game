@tool
class_name VisualPhase
extends Resource

## A reusable list for casting, contact or a persistent status. Zero uses the
## action length during a wind-up and the contact default otherwise.
@export var seconds := 0.0
@export var components: Array[VisualComponent] = []
@export var priority := VisualComponent.Priority.NORMAL
@export var overlap_offset := Vector2.ZERO

func valid() -> bool:
	if not is_finite(seconds) or seconds < 0 or not overlap_offset.is_finite() or priority not in VisualComponent.Priority.values(): return false
	var seen := {}
	for part in components:
		if not part or not part.valid(): return false
		if (part is TrailEffect or part is ProjectileBodyEffect) and not self is ProjectileProfile: return false
		if part.key:
			if seen.has(part.key): return false
			seen[part.key] = true
	return not components.is_empty()

func lifetime(base: int) -> int:
	var result := base
	for part in components:
		result = maxi(result,BattleState.ticks(part.delay) + (BattleState.ticks(part.duration) if part.duration else base))
	return result
