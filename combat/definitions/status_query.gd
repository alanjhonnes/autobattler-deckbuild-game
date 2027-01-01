@tool
class_name StatusQuery
extends Resource

enum Source { ANY, CASTER, OTHER, SPECIFIC }
enum Measure { COUNT, DISTINCT_STATUSES, DISTINCT_TYPES, SHORTEST, LONGEST, PRESENT }
@export var status: StatusDefinition
@export var beneficial_only := false
## Zero leaves counts uncapped. Duration measurements are always in seconds.
@export_range(0,512) var count_limit := 0
@export_enum("Any:-1","Tag:0","Buff:1","Ailment:2","Curse:3","Stance:4","Empowerment:5") var category := -1
@export var required_types: Array[StringName] = []
@export var source := Source.ANY
@export var source_id := -1
## Seconds, inclusive. A negative maximum disables the upper bound.
@export var minimum_seconds := 0.0
@export var maximum_seconds := -1.0

func valid() -> bool:
	if count_limit < 0: return false
	if category != -1 and category not in StatusDefinition.Category.values(): return false
	if source not in Source.values() or (source == Source.SPECIFIC and source_id < 0): return false
	for kind in required_types:
		if kind not in SkillTypeRegistry.IDS: return false
	return is_finite(minimum_seconds) and minimum_seconds >= 0 and is_finite(maximum_seconds) and (maximum_seconds == -1 or maximum_seconds >= minimum_seconds)

func matches(stack: StatusInstance, actor: CombatantState, ticks_ahead := 0) -> bool:
	# Timers advance before actions complete on the same tick.
	if ticks_ahead > 0 and stack.timed and stack.remaining <= ticks_ahead: return false
	if status and stack.definition.id != status.id: return false
	if beneficial_only and stack.definition.category not in [StatusDefinition.Category.BUFF,StatusDefinition.Category.STANCE,StatusDefinition.Category.EMPOWERMENT]: return false
	if category != -1 and stack.definition.category != category: return false
	if source == Source.SPECIFIC and stack.source_id != source_id: return false
	if source in [Source.CASTER,Source.OTHER] and (not actor or (actor.id == stack.source_id) != (source == Source.CASTER)): return false
	for kind in required_types:
		if kind not in stack.carried_types: return false
	if minimum_seconds > 0 or maximum_seconds >= 0:
		if not stack.timed: return false
		var seconds := float(stack.remaining - ticks_ahead) / BattleState.HZ
		if seconds < minimum_seconds or (maximum_seconds >= 0 and seconds > maximum_seconds): return false
	return true

func read(actor: CombatantState, holder: CombatantState, measure := Measure.COUNT, ticks_ahead := 0) -> float:
	var distinct := {}
	var count := 0
	var ticks := -1
	for stack in holder.statuses:
		if not matches(stack,actor,ticks_ahead): continue
		match measure:
			Measure.PRESENT: return 1
			Measure.COUNT: count += 1
			Measure.DISTINCT_STATUSES: distinct[stack.definition.id] = true
			Measure.DISTINCT_TYPES:
				for kind in stack.carried_types: distinct[kind] = true
			Measure.SHORTEST, Measure.LONGEST:
				if not stack.timed: continue
				if ticks < 0 or (stack.remaining < ticks) == (measure == Measure.SHORTEST):
					ticks = stack.remaining
	if ticks >= 0: return float(ticks - ticks_ahead) / BattleState.HZ
	var total := count + distinct.size()
	return mini(count_limit,total) if count_limit else total

func describe() -> String:
	var parts := PackedStringArray()
	if count_limit: parts.append("up to %d" % count_limit)
	if beneficial_only: parts.append("beneficial")
	if status: parts.append(status.title)
	if category >= 0: parts.append(StatusDefinition.Category.keys()[category].capitalize())
	for kind in required_types: parts.append(String(kind).capitalize())
	if source == Source.CASTER: parts.append("from caster")
	if source == Source.OTHER: parts.append("from others")
	if source == Source.SPECIFIC: parts.append("from unit %d" % source_id)
	if minimum_seconds > 0: parts.append("≥ %ss left" % minimum_seconds)
	if maximum_seconds >= 0: parts.append("≤ %ss left" % maximum_seconds)
	return " ".join(parts) if parts else "statuses"
