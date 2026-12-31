extends RefCounted

const Stat = CombatStat.Type
const Modifier = preload("res://combat/definitions/stat_modifier.gd")

var unit: CombatantDefinition
var _statuses: Array[StatusInstance]
# Optional counters for headless combat benchmarks. Leave disabled in play.
static var profile := false
static var sorts := 0
static var candidates := 0
static var resolutions := 0
static var scans := 0
var revision := 0
var _cache: Dictionary[CombatStat.Type, float] = {}
var _bases: Dictionary[CombatStat.Type, float] = {}
var max_health: int:
	get: return int(get_value(Stat.MAX_HEALTH))
var max_energy: int:
	get: return int(get_value(Stat.MAX_ENERGY))
var max_adrenaline: int:
	get: return int(get_value(Stat.MAX_ADRENALINE))

## Keep a reference to the live status list, never to its owning combatant.
func _init(data: CombatantDefinition, active: Array[StatusInstance] = []) -> void:
	unit = data
	_statuses = active

func base_value(key: CombatStat.Type) -> float:
	match key:
		Stat.ATTACK: return unit.attack
		Stat.ATTACK_SPEED: return unit.attack_speed
		Stat.CAST_SPEED: return unit.cast_speed
		Stat.ARMOR: return unit.armor
		Stat.BLOCK_CHANCE, Stat.ATTACK_BLOCK_CHANCE: return 0.0
		Stat.RECHARGE_RATE, Stat.WEAPON_DAMAGE, Stat.HIT_CHANCE, Stat.HIT_DAMAGE_TAKEN, \
		Stat.HEALING_RECEIVED, Stat.HEALING_DEALT, Stat.DIRECT_DAMAGE_DEALT, Stat.PERIODIC_DAMAGE_DEALT: return 1.0
		Stat.MAX_HEALTH: return unit.max_health
		Stat.MAX_ENERGY: return unit.max_energy
		Stat.MAX_ADRENALINE: return unit.max_adrenaline
		Stat.ENERGY_REGEN: return unit.regeneration
	assert(false, "Unknown combat stat")
	return 0.0

func invalidate() -> void:
	revision += 1
	_cache.clear()

# Presentation tracks every visible mutation. Only evict affected stat values.
func status_changed(data: StatusDefinition, previous: StatusDefinition = null) -> void:
	revision += 1
	_evict(data)
	if previous and previous != data: _evict(previous)

func _evict(data: StatusDefinition) -> void:
	if data.block_from_potency: _cache.erase(Stat.BLOCK_CHANCE)
	for key in data.modifiers: _cache.erase(key)
	for entry in data.stat_modifiers: _cache.erase(entry.stat)

func get_value(key: CombatStat.Type) -> float:
	var base := base_value(key)
	if not _cache.has(key) or _bases[key] != base:
		_bases[key] = base
		if profile: resolutions += 1
		_cache[key] = _resolve(key, base, 0)
	return _cache[key]

## Compute on demand so the normal combat path never allocates a source list.
func breakdown(key: CombatStat.Type) -> Dictionary:
	var base := base_value(key)
	var trace := {"base": base, "sources": [], "override_index": -1}
	trace["value"] = _resolve(key, base, 0, trace)
	return trace

## Future offsets for cooldown previews bypass the current-value cache.
func _resolve(key: CombatStat.Type, flat: float, ticks_ahead: int, trace: Variant = null) -> float:
	var increased := 0.0
	var multiplier := 1.0
	var winner: Modifier
	for index in range(-1, _statuses.size()):
		var entries: Array[Modifier]
		if index == -1:
			entries = unit.equipment.stat_modifiers
		else:
			var status := _statuses[index]
			if ticks_ahead > 0 and status.timed and status.remaining <= ticks_ahead: continue
			# Original status dictionaries store flat additions in the stat's own units.
			var addition := float(status.definition.modifiers.get(key, 0.0))
			if key == Stat.BLOCK_CHANCE and status.definition.block_from_potency:
				addition += status.potency / 100.0
			flat += addition
			if trace != null and addition != 0:
				trace.sources.append({"id": status.definition.id, "operation": Modifier.Operation.FLAT, "value": addition, "priority": 0})
			entries = status.definition.stat_modifiers
		for entry in entries:
			if entry.stat != key: continue
			if trace != null:
				var source := unit.equipment.id if index == -1 else _statuses[index].definition.id
				trace.sources.append({"id": source, "operation": entry.operation, "value": entry.value, "priority": entry.priority})
			match entry.operation:
				Modifier.Operation.FLAT: flat += entry.value
				Modifier.Operation.INCREASED: increased += entry.value
				Modifier.Operation.MULTIPLY: multiplier *= entry.value
				Modifier.Operation.OVERRIDE:
					if not winner or entry.priority >= winner.priority:
						winner = entry
						if trace != null: trace.override_index = trace.sources.size() - 1
	var value := winner.value if winner else flat * maxf(0.0, 1.0 + increased) * multiplier
	if trace != null:
		trace.flat_total = flat
		trace.increased = increased
		trace.multiplier = multiplier
		trace.before_limits = value
	match key:
		Stat.BLOCK_CHANCE, Stat.HIT_CHANCE: return clampf(value, 0.0, 1.0)
		Stat.MAX_HEALTH: return maxf(1, roundf(value))
		Stat.MAX_ENERGY, Stat.MAX_ADRENALINE: return maxf(0, roundf(value))
	return maxf(0.0, value)

func attack_value() -> float:
	return get_value(Stat.ATTACK) * get_value(Stat.WEAPON_DAMAGE)

func weapon_time(speed_factor := 1.0) -> float:
	var speed := speed_factor * get_value(Stat.ATTACK_SPEED)
	return unit.equipment.attack_time / speed if speed > 0 else INF

func attack_summary() -> String:
	var interval := weapon_time()
	var damage := roundi(attack_value())
	if not is_finite(interval): return "%d damage  ·  Attack paused" % damage
	return "%d damage  ·  %.2fs attack time  ·  %.2f DPS" % [damage, interval, damage / interval]

func activation_time(skill: SkillDefinition, seconds := skill.cast_time) -> float:
	if skill.timing == SkillDefinition.Timing.INSTANT: return 0.0
	if skill.timing == SkillDefinition.Timing.CAST:
		var cast_speed := get_value(Stat.CAST_SPEED)
		return seconds / cast_speed if cast_speed > 0 else INF
	return weapon_time(skill.weapon_speed)

func _next_expiry(elapsed: int) -> int:
	var expiry := -1
	for status in _statuses:
		if status.timed and status.remaining > elapsed and (expiry < 0 or status.remaining < expiry):
			expiry = status.remaining
	return expiry

func _rate_at(elapsed: int) -> float:
	return get_value(Stat.RECHARGE_RATE) if elapsed == 0 else _resolve(Stat.RECHARGE_RATE,1.0,elapsed)

func cooldown_work(ticks: int) -> float:
	var work := 0.0
	var elapsed := 0
	while elapsed < ticks:
		var expiry := _next_expiry(elapsed)
		var end := ticks if expiry < 0 else mini(ticks,expiry)
		work += (end - elapsed) * _rate_at(elapsed)
		elapsed = end
	return work

## Project each interval of constant recharge, assuming no new effects.
func cooldown_seconds(work: float) -> float:
	var elapsed := 0
	while work > 0:
		var expiry := _next_expiry(elapsed)
		var rate := _rate_at(elapsed)
		if rate > 0 and (expiry < 0 or work <= (expiry - elapsed) * rate):
			return (elapsed + ceilf(work / rate)) / BattleState.HZ
		if expiry < 0: return INF
		work -= (expiry - elapsed) * rate
		elapsed = expiry
	return float(elapsed) / BattleState.HZ
