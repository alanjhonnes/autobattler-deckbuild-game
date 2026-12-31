extends RefCounted

## Derived from CombatantState.statuses. Buckets never own the canonical order.
const Stats = preload("res://combat/simulation/stat_resolver.gd")
const PERIODIC = preload("res://combat/effects/periodic_damage_behavior.gd")
const MITIGATION = preload("res://combat/effects/mitigation_behavior.gd")
const REGEN = preload("res://combat/effects/regeneration_behavior.gd")

var _by_id := {}
var _groups := {}
var attack_modifiers: Array[StatusInstance] = []

var _by_category := {}
var _live := {}
var _counts: Dictionary[StringName,int] = {}
var _ordered: Array[StatusInstance] = []
var _dirty := true
var _hooks := {}
var _sorted_hooks := {}
var _empty: Array[StatusInstance] = []
var independent := 0
var stuns := 0
var ailments := 0

func _init() -> void:
	_empty.make_read_only()

func exclusive(key: StringName) -> StatusInstance:
	return _groups.get(key)

func unbind(stack: StatusInstance) -> void:
	var key := stack.group()
	if key and exclusive(key) == stack: _groups.erase(key)

func bind_group(stack: StatusInstance) -> void:
	var key := stack.group()
	if key: _groups[key] = stack

## Borrow for read-only previews. Use category() when effects may remove grants.
func empowerments() -> Array[StatusInstance]:
	return _by_category.get(StatusDefinition.Category.EMPOWERMENT,_empty)


func contains(stack: StatusInstance) -> bool:
	return _live.has(stack)

func count(id: StringName) -> int:
	return _counts.get(id,0)

func counts() -> Dictionary[StringName,int]:
	return _counts.duplicate()

func first(id: StringName) -> StatusInstance:
	return _by_id[id][0] if _by_id.has(id) else null

func matching(id: StringName) -> Array[StatusInstance]:
	return _by_id[id].duplicate() if _by_id.has(id) else _empty.duplicate()

func has_category(key: StatusDefinition.Category) -> bool:
	return _by_category.has(key)

func category(key: StatusDefinition.Category) -> Array[StatusInstance]:
	return _by_category[key].duplicate() if _by_category.has(key) else _empty.duplicate()

func duration(id: StringName, shortest: bool) -> int:
	if not _by_id.has(id): return 0
	var bucket: Array[StatusInstance] = _by_id[id]
	if Stats.profile: Stats.scans += bucket.size()
	var ticks := bucket[0].remaining
	for stack in bucket:
		ticks = mini(ticks,stack.remaining) if shortest else maxi(ticks,stack.remaining)
	return ticks

func _bucket(table: Dictionary, key: Variant, stack: StatusInstance, add: bool) -> void:
	if add:
		if not table.has(key):
			var entries: Array[StatusInstance] = []
			table[key] = entries
		table[key].append(stack)
	else:
		table[key].erase(stack)
		if table[key].is_empty(): table.erase(key)

func _subscribe(stack: StatusInstance, add: bool) -> void:
	var hooks := {}
	for state in stack.triggers:
		# The dispatcher captures departing rules directly from the removed stack.
		# Self-only rules never observe another status leaving the holder.
		if not state.rule.self_end_only: hooks[state.rule.trigger] = true
	# Custom behaviors can change their subscriptions. Keep their live check
	# in the dispatcher. Only skip exact built-ins that never react.
	for behavior in stack.definition.behaviors:
		var script: Script = behavior.get_script()
		if script == PERIODIC or script == MITIGATION or script == REGEN: continue
		for hook in CombatReaction.Hook.values(): hooks[hook] = true
		break
	for hook in hooks:
		_bucket(_hooks,hook,stack,add)
		_sorted_hooks.erase(hook)

func update(stack: StatusInstance, add: bool) -> void:
	var data := stack.definition
	var delta := 1 if add else -1
	if add:
		_live[stack] = true
		bind_group(stack)
		if data.attack_condition: attack_modifiers.append(stack)
	else:
		_live.erase(stack)
		unbind(stack)
		if data.attack_condition: attack_modifiers.erase(stack)
	_bucket(_by_id,data.id,stack,add)
	_bucket(_by_category,data.category,stack,add)
	var next := count(data.id) + delta
	if next: _counts[data.id] = next
	else: _counts.erase(data.id)
	if data.category == StatusDefinition.Category.AILMENT and next == (1 if add else 0):
		ailments += delta
	if data.stacking == StatusDefinition.Stacking.INDEPENDENT: independent += delta
	if data.stuns: stuns += delta
	_subscribe(stack,add)
	if not _dirty:
		_dirty = true
		_ordered = []

func _snapshot(source: Array[StatusInstance]) -> Array[StatusInstance]:
	var result := source.duplicate()
	if result.size() > 1:
		if Stats.profile: Stats.sorts += 1
		result.sort_custom(StatusInstance.before)
	result.make_read_only()
	return result

func ordered(source: Array[StatusInstance]) -> Array[StatusInstance]:
	if source.is_empty(): return _empty
	if _dirty:
		_ordered = _snapshot(source)
		_dirty = false
	return _ordered

func listeners(hook: CombatReaction.Hook) -> Array[StatusInstance]:
	if not _hooks.has(hook): return _empty
	if not _sorted_hooks.has(hook): _sorted_hooks[hook] = _snapshot(_hooks[hook])
	return _sorted_hooks[hook]
