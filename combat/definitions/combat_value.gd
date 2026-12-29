class_name CombatValue
extends Resource

enum Field { HP, MAX_HP, MISSING_HP, HP_RATIO, ENERGY, ADRENALINE, ARMOR, STACKS, DISTINCT_AILMENTS, SHORTEST, LONGEST, ENERGY_PAID, ADRENALINE_PAID, EVENT_AMOUNT }
@export var field := Field.HP
@export var caster := false
@export var status: StatusDefinition
@export var coefficient := 1.0

func valid(action_allowed: bool, event_allowed: bool) -> bool:
	if field not in Field.values() or not is_finite(coefficient): return false
	if field in [Field.STACKS,Field.SHORTEST,Field.LONGEST] and not status: return false
	if field in [Field.ENERGY_PAID,Field.ADRENALINE_PAID]: return action_allowed
	return field != Field.EVENT_AMOUNT or event_allowed

func read(actor: CombatantState, target: CombatantState, ctx: EffectContext = null) -> float:
	if ctx and ctx.strike_values.has(self): return ctx.strike_values[self]
	var unit := actor if caster else target
	match field:
		Field.HP: return unit.health
		Field.MAX_HP: return unit.max_health
		Field.MISSING_HP: return unit.max_health - unit.health
		Field.HP_RATIO: return unit.health_ratio()
		Field.ENERGY: return unit.energy
		Field.ADRENALINE: return unit.adrenaline
		Field.ARMOR: return unit.stats.get_value(CombatStat.Type.ARMOR)
		Field.ENERGY_PAID: return ctx.action.energy_paid if ctx and ctx.action else 0
		Field.ADRENALINE_PAID: return ctx.action.adrenaline_paid if ctx and ctx.action else 0
		Field.EVENT_AMOUNT: return ctx.event_amount if ctx else 0
		Field.DISTINCT_AILMENTS:
			var ids := {}
			for stack in unit.in_category(StatusDefinition.Category.AILMENT): ids[stack.definition.id] = true
			return ids.size()
	var count := 0
	var ticks := 0
	for stack in unit.statuses:
		if stack.definition.id != status.id: continue
		if count == 0: ticks = stack.remaining
		elif field == Field.SHORTEST: ticks = mini(ticks,stack.remaining)
		else: ticks = maxi(ticks,stack.remaining)
		count += 1
	return count if field == Field.STACKS else float(ticks) / BattleState.HZ

func describe() -> String:
	if field >= Field.ENERGY_PAID: return String(Field.keys()[field]).to_lower().replace("_"," ")
	var name := "caster " if caster else "target "
	if status: name += status.title + " "
	return name + String(Field.keys()[field]).to_lower().replace("_"," ")
