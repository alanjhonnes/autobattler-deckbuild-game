extends Resource

@export var thresholds: PackedInt32Array
@export var budgets: PackedInt32Array
@export var prices: PackedInt32Array
@export var health_gain := 40
@export var length := 80
@export var fights_per_level := 4
@export var camp_interval := 10
@export var extra_camps := PackedInt32Array([76])

var max_level: int:
	get: return thresholds.size()
@export var enemy_health_growth := 0.05
@export var enemy_damage_growth := 0.10
@export var adventure_damage := 0.65
@export var starting_damage := 0.48
@export var damage_ramp_start := 3.0
@export var damage_ramp_levels := 4.0

func valid() -> bool:
	if thresholds.is_empty() or budgets.size() != max_level or prices.is_empty() or thresholds[0] != 0 or length < 1 or fights_per_level < 1 or camp_interval < 1:
		return false
	for i in max_level:
		if budgets[i] <= 0: return false
		if i and (thresholds[i] <= thresholds[i-1] or budgets[i] < budgets[i-1]): return false
	for i in prices.size():
		if prices[i] <= 0 or (i > 0 and prices[i] < prices[i-1]): return false
	for value in [enemy_health_growth, enemy_damage_growth, adventure_damage, starting_damage, damage_ramp_start, damage_ramp_levels]:
		if not is_finite(value) or value < 0: return false
	if damage_ramp_levels <= 0: return false
	return true

func level(xp: int) -> int:
	return clampi(thresholds.bsearch(xp, false), 1, max_level)

func scheduled(start: int, stage: int) -> int:
	return mini(max_level, start + floori(float(stage) / fights_per_level))

func reward(start: int, stage: int) -> int:
	var current := scheduled(start, stage)
	if current == max_level:
		return 0
	var gap := thresholds[current] - thresholds[current-1]
	return floori(gap * (stage % fights_per_level + 1) / float(fights_per_level)) - floori(gap * (stage % fights_per_level) / float(fights_per_level))

func camp(completed: int) -> bool:
	return completed > 0 and completed < length and (completed % camp_interval == 0 or completed in extra_camps)

func damage_factor(at_level: int) -> float:
	var base_damage := lerpf(starting_damage,adventure_damage,clampf((at_level-damage_ramp_start)/damage_ramp_levels,0,1))
	return base_damage * (1.0 + enemy_damage_growth * (at_level - 1))


func enemy(base: CombatantDefinition, at_level: int) -> CombatantDefinition:
	var unit := base.duplicate_deep(Resource.DEEP_DUPLICATE_ALL) as CombatantDefinition
	var multiplier := damage_factor(at_level)
	unit.max_health = roundi(base.max_health * (1.0 + enemy_health_growth * (at_level - 1)))
	unit.weapon = base.equipment.duplicate()
	unit.weapon.attack_damage = maxi(1, roundi(base.attack * multiplier))
	var skills := [unit.basic_attack]
	for rule in unit.priorities:
		if not skills.has(rule.skill):
			skills.append(rule.skill)
	var scaled := {}
	for skill in skills:
		for effect in skill.all_effects():
			if scaled.has(effect): continue
			scaled[effect] = true
			effect.scale_enemy(multiplier)
	return unit


func preparation_camp(completed: int) -> bool:
	return completed in extra_camps
