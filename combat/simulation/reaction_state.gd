class_name ReactionState
extends RefCounted

var rule: TriggeredReaction
var activations := 0
var remaining := 0
# Counts qualifying events, including partial progress toward the next activation.
var counts := {}

func scope_key(ctx: EffectContext) -> String:
	match rule.scope:
		TriggeredReaction.Scope.SKILL:
			return "skill/" + String(ctx.action.skill.id) if ctx.action else ""
		TriggeredReaction.Scope.TARGET, TriggeredReaction.Scope.SOURCE:
			var unit := ctx.target() if rule.scope == TriggeredReaction.Scope.TARGET else ctx.actor()
			if unit.hostile: return "enemy/" + str(unit.id)
			return "ally/" + (String(unit.definition.instance_id) if unit.definition.instance_id else str(unit.id))
	return "global"

func qualifies(ctx: EffectContext) -> bool:
	if rule.scope == TriggeredReaction.Scope.GLOBAL and rule.every == 1: return true
	var key := scope_key(ctx)
	if key.is_empty(): return false
	var n: int = counts.get(key,0)
	if rule.activation_limit and n >= rule.activation_limit * rule.every: return false
	counts[key] = n + 1
	return (n + 1) % rule.every == 0

func snapshot(between_fights: bool) -> Array:
	var saved := [activations,remaining]
	if counts:
		var progress := {}
		for key: String in counts:
			if between_fights and key.begins_with("enemy/"): continue
			progress[key] = counts[key]
		if progress: saved.append(progress)
	return saved

static func valid_snapshot(values: Array, data: TriggeredReaction) -> bool:
	if values.size() not in [2,3]: return false
	if not BattleState._whole(values[0]) or not BattleState._whole(values[1]): return false
	if values[0] == 0 and values[1] > 0: return false
	if values[1] > BattleState.ticks(data.cooldown): return false
	if data.scope == TriggeredReaction.Scope.GLOBAL and data.activation_limit and values[0] > data.activation_limit: return false
	if values.size() == 2: return data.scope != TriggeredReaction.Scope.GLOBAL or data.every == 1 or values[0] == 0
	if not values[2] is Dictionary: return false
	var fired := 0
	for key in values[2]:
		if not key is String: return false
		match data.scope:
			TriggeredReaction.Scope.GLOBAL:
				if data.every == 1 or key != "global": return false
			TriggeredReaction.Scope.SKILL:
				if not key.begins_with("skill/") or key.length() <= 6: return false
			_:
				if not key.begins_with("ally/") or key.length() <= 5: return false
		var n = values[2][key]
		if not BattleState._whole(n) or n < 1 or n > 9007199254740991: return false
		if data.activation_limit and n > data.activation_limit * data.every: return false
		fired += floori(float(n) / data.every)
	return fired == values[0] if data.scope in [TriggeredReaction.Scope.GLOBAL,TriggeredReaction.Scope.SKILL] else fired <= values[0]

func _init(data: TriggeredReaction) -> void:
	rule = data

func ready() -> bool:
	return remaining == 0 and (rule.scope != TriggeredReaction.Scope.GLOBAL or rule.activation_limit == 0 or activations < rule.activation_limit)

func commit() -> void:
	activations += 1
	remaining = BattleState.ticks(rule.cooldown)

func details() -> String:
	var info := PackedStringArray()
	if rule.scope == TriggeredReaction.Scope.GLOBAL:
		if rule.every > 1: info.append("%d/%d" % [int(counts.get("global",0)) % rule.every,rule.every])
		if rule.activation_limit: info.append("%d/%d uses left" % [maxi(0,rule.activation_limit-activations),rule.activation_limit])
	if rule.cooldown: info.append("%.2fs cooldown remaining" % (float(remaining)/BattleState.HZ))
	return " · ".join(info)
