@tool
extends Resource

enum Anchor { TARGET, CASTER, ORIGINAL_TARGET, GRANTER, REACTION_OWNER }
enum Scope { EVENT, ACTIVATION, RECIPIENT, APPLICATION, TICK_RECIPIENT }
enum Condition { LANDED, DAMAGE, BONUS, LETHAL, ABSORBED, BLOCKED, MISSED, INTERRUPTED, APPLIED, REFRESHED, REJECTED, CONSUMED, EXPIRED }
const EVENTS := [BattleEvent.HIT,BattleEvent.HEAL,BattleEvent.INTERRUPT,BattleEvent.PROTECT,BattleEvent.STATUS,
		BattleEvent.APPLY_STACK,BattleEvent.PERIODIC_DAMAGE,BattleEvent.CLEANSE,BattleEvent.GRANT,BattleEvent.REFRESH,
		BattleEvent.CONSUME,BattleEvent.GRANT_EXPIRED,BattleEvent.EXPIRE,BattleEvent.PASSIVE,BattleEvent.START,BattleEvent.CANCEL,
		BattleEvent.DEFEAT,BattleEvent.INDIRECT_DAMAGE,BattleEvent.STACKS_CONSUMED]

@export var event := BattleEvent.HEAL
@export var anchor := Anchor.TARGET
@export var source := Anchor.CASTER
@export var scope := Scope.EVENT
@export var conditions: Array[Condition] = []
@export var visual: SkillVisual
@export var audio_family: StringName
@export var delay := 0.0
@export var replace_default := true

func matches(e: BattleEvent) -> bool:
	if e.kind != event: return false
	if not e.applied and Condition.REJECTED not in conditions: return false
	if e.missed and Condition.MISSED not in conditions: return false
	for test in conditions:
		match test:
			Condition.LANDED: if e.kind != BattleEvent.HIT or not e.landed: return false
			Condition.DAMAGE: if e.kind not in [BattleEvent.HIT,BattleEvent.PERIODIC_DAMAGE,BattleEvent.INDIRECT_DAMAGE] or e.amount <= 0: return false
			Condition.BONUS: if e.bonus <= 0: return false
			Condition.LETHAL: if not e.lethal: return false
			Condition.ABSORBED: if not e.landed or not e.blocked: return false
			Condition.BLOCKED: if e.landed or not e.blocked: return false
			Condition.MISSED: if not e.missed: return false
			Condition.INTERRUPTED: if not e.interrupted_id: return false
			Condition.APPLIED: if not e.applied or e.refreshed: return false
			Condition.REFRESHED: if not e.refreshed: return false
			Condition.REJECTED: if e.applied: return false
			Condition.CONSUMED: if e.kind not in [BattleEvent.CONSUME,BattleEvent.STACKS_CONSUMED]: return false
			Condition.EXPIRED: if e.kind not in [BattleEvent.EXPIRE,BattleEvent.GRANT_EXPIRED]: return false
	return true

func unit(e: BattleEvent, role: Anchor) -> int:
	match role:
		Anchor.CASTER: return e.actor_id
		Anchor.ORIGINAL_TARGET: return e.anchor_id if e.anchor_id >= 0 else e.target_id
		Anchor.GRANTER: return e.origin_id
		Anchor.REACTION_OWNER: return e.reaction_owner_id
	return e.target_id

func valid() -> bool:
	for test in conditions:
		if test not in Condition.values(): return false
	return event in EVENTS and anchor in Anchor.values() and source in Anchor.values() and scope in Scope.values() and (
		is_finite(delay) and delay >= 0 and (visual or audio_family) and (not visual or visual.valid_style()) and audio_family in SkillVisual.AUDIO)
