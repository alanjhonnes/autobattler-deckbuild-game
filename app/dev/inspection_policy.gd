extends PriorityAI

# Capture the state that led to a choice before start() spends resources or
# changes the target. Keep only the latest selection for each combatant.
var last := {}
var manual := {}


func choose(actor: CombatantState, state: BattleState) -> Choice:
	if manual.has(actor.id):
		return null
	var choice := super.choose(actor,state)
	if choice:
		last[actor.id] = _snapshot(actor,state,choice)
	return choice


func preview(actor: CombatantState, state: BattleState) -> Dictionary:
	var choice: Choice
	if actor.health and not state.outcome and not actor.pending and not manual.has(actor.id):
		choice = super.choose(actor,state)
	return _snapshot(actor,state,choice)


func _snapshot(actor: CombatantState, state: BattleState, choice: Choice) -> Dictionary:
	var rows := []
	var pick := -1
	var rules := actor.definition.priorities
	for i in actor.loadout.slots.size():
		var slot := actor.loadout.get_slot(i)
		var rule := rules[i] if i < rules.size() else _fallback
		var skill := slot.definition
		var preview := ActionRules.preview(actor,slot)
		var candidates := []
		var eligible := []
		var reasons := []
		for target in state.units:
			if (actor.hostile == target.hostile) != skill.targets_ally:
				continue
			var reason := ActionRules.rejection(actor,slot,target)
			if not reason:
				var unmet := rule.unmet_condition(actor,target,state,slot)
				if unmet: reason = "Unmet rule · " + unmet.describe()
			if not reason:
				eligible.append(target.id)
			elif target.health and reason not in reasons:
				reasons.append(reason)
			candidates.append({"id":target.id,"reason":reason,"hp":target.health,"max_hp":target.max_health})
		var target_id := -1
		var targets: Array[int] = []
		var chosen := choice != null and choice.slot == slot
		var note := ""
		if chosen:
			pick = i
			target_id = choice.target.id
		elif eligible:
			var preferred := _select(actor,state,slot,rule)
			if preferred: target_id = preferred.id
		if target_id >= 0:
			targets = ActionRules.check(actor,slot,state.units[target_id]).recipients
		if state.outcome:
			note = "Battle complete"
		elif not actor.health:
			note = "Defeated"
		elif rule.manual_only:
			note = "Manual only"
		elif not slot.is_ready():
			var seconds := actor.stats.cooldown_seconds(slot.work_remaining)
			note = "Cooldown  %.2f s" % seconds if is_finite(seconds) else "Cooldown paused"
		elif not eligible:
			note = reasons[0] if reasons.size() == 1 else "No eligible target"
		elif chosen:
			note = "Selected"
		elif actor.pending:
			note = "Order queued"
		elif manual.has(actor.id):
			note = "AI disabled"
		else:
			note = "Lower priority"
		var ranking := PackedStringArray()
		for metric in rule.rankings:
			if metric.kind == TargetRanking.Kind.LOWEST_HEALTH:
				ranking.append("lowest HP %")
			elif metric.kind in [TargetRanking.Kind.HIGHEST_QUERY,TargetRanking.Kind.LOWEST_QUERY]:
				ranking.append(metric.query_label())
			elif metric.kind == TargetRanking.Kind.FASTEST_WEAPON:
				ranking.append("fastest weapon")
			elif not actor.hostile and not skill.targets_ally:
				ranking.append("party focus")
		ranking.append("slot order")
		rows.append({"name":skill.title,"note":note,"target":target_id,"targets":targets,
			"eligible":eligible,"candidates":candidates,"rule":rule.describe(),
			"ranking":" → ".join(ranking),"cost":"%d EN   ·   %d ADR   ·   %.2fs" % [preview.energy,preview.adrenaline,preview.duration]})
	return {"tick":state.tick,"rows":rows,"pick":pick,"focus":state.focus_id}
