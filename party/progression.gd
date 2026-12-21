extends Resource

@export var thresholds: PackedInt32Array
@export var budgets: PackedInt32Array
@export var prices: PackedInt32Array
@export var health_gain := 40
@export var damage_gain := 2
@export var length := 80
@export var enemy_health_growth := 2.0 / 11.0
@export var enemy_damage_growth := 0.10
@export var adventure_damage := 0.65
@export var starting_damage := 0.48

func valid() -> bool:
	if thresholds.size() != 20 or budgets.size() != 20 or prices.size() != 20 or thresholds[0] != 0 or length < 1:
		return false
	for i in 20:
		if budgets[i] <= 0 or prices[i] <= 0:
			return false
		if i and (thresholds[i] <= thresholds[i-1] or budgets[i] < budgets[i-1] or prices[i] < prices[i-1]):
			return false
	return true

func level(xp: int) -> int:
	return clampi(thresholds.bsearch(xp, false), 1, 20)

func scheduled(start: int, stage: int) -> int:
	return mini(20, start + floori(stage / 4.0))

func reward(start: int, stage: int) -> int:
	var current := scheduled(start, stage)
	if current == 20:
		return 0
	var gap := thresholds[current] - thresholds[current-1]
	return floori(gap * (stage % 4 + 1) / 4.0) - floori(gap * (stage % 4) / 4.0)

func camp(completed: int) -> bool:
	return completed > 0 and completed < length and (completed % 10 == 0 or completed == 76)

func damage_factor(at_level: int) -> float:
	var base_damage := lerpf(starting_damage,adventure_damage,clampf((at_level-3)/4.0,0,1))
	return base_damage * (1.0 + enemy_damage_growth * (at_level - 1))


func enemy(base: CombatantDefinition, at_level: int) -> CombatantDefinition:
	var unit := base.duplicate_deep(Resource.DEEP_DUPLICATE_ALL) as CombatantDefinition
	var multiplier := damage_factor(at_level)
	unit.max_health = roundi(base.max_health * (1.0 + enemy_health_growth * (at_level - 1)))
	unit.attack = roundi(base.attack * multiplier)
	var skills := [unit.basic_attack]
	for rule in unit.priorities:
		if not skills.has(rule.skill):
			skills.append(rule.skill)
	for skill in skills:
		for effect in skill.effects:
			if effect is DamageEffect and not effect.use_attack:
				effect.amount = roundi(effect.amount * multiplier)
			elif effect is PoisonEffect:
				effect.damage_per_second = roundi(effect.damage_per_second * multiplier)
	return unit
