extends RefCounted

## Direct hits only. Attempt reactions run before this step. The caller commits
## health loss and records the result before notifying resolved-hit reactions.
static func resolve(context: EffectContext, target: CombatantState, result: HitResult) -> void:
	if not result.landed: return
	var chance := target.stats.get_value(CombatStat.Type.BLOCK_CHANCE)
	var attack_block := target.stats.get_value(CombatStat.Type.ATTACK_BLOCK_CHANCE)
	if attack_block > 0 and GameplayTag.ATTACK in context.tags():
		chance = minf(1.0, chance + attack_block)
	if chance > 0 and (chance == 1.0 or target.block_rng.randf() < chance):
		result.chance_block = true
		result.landed = false
		result.blocked = result.raw_damage()
		result.mitigations.append({"status_id": &"block", "status_title": "Block",
			"source_id": target.id, "amount": result.blocked, "consumed": false})
		return

	# Use a snapshot because mitigation can consume a status.
	for status in target.ordered_statuses():
		for behavior in status.definition.behaviors:
			if not target.status_index.contains(status): break
			var remaining := maxi(0, result.raw_damage() - result.blocked)
			result.blocked += clampi(behavior.mitigate(context, status, result, remaining), 0, remaining)

	var incoming := maxi(0, result.raw_damage() - result.blocked)
	var armor := target.stats.get_value(CombatStat.Type.ARMOR)
	var after_armor := CombatantDefinition.damage_after_armor(incoming, armor * (1.0 - context.penetration()))
	result.armor_prevented = incoming - after_armor
	result.amount = after_armor # The health commit caps this after conditional consumption.
