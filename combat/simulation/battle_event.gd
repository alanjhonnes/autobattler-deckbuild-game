@tool
class_name BattleEvent
extends RefCounted

const START := &"start"
const QUEUED := &"queued"
const DROPPED := &"dropped"
const HIT := &"hit"
const PASSIVE := &"passive"
const HEAL := &"heal"
const STATUS := &"status"
const PROTECT := &"protect"
const APPLY_STACK := &"stack_applied"
const STACKS_CONSUMED := &"stacks_consumed"
const INDIRECT_DAMAGE := &"indirect_damage"
const PERIODIC_DAMAGE := &"periodic_damage"
const GRANT := &"empowerment_granted"
const REFRESH := &"empowerment_refreshed"
const CONSUME := &"empowerment_consumed"
const GRANT_EXPIRED := &"empowerment_expired"
const CLEANSE := &"cleanse"
const INTERRUPT := &"interrupt"
const EXPIRE := &"expire"
const DEFEAT := &"defeat"
const CANCEL := &"cancel"
const END := &"end"

## Values only. Views never need to retain the originating battle.
enum Origin { SKILL, PASSIVE, STATUS, EMPOWERMENT }
var origin := Origin.SKILL
var emitter_id: StringName
var reaction_owner_id := -1
var application_owner_id := -1
var anchor_id := -1
var application_version := 0
var activation_id := 0
var interrupted_id := 0
var binding_id: StringName
var origin_id := -1
var category := -1
var lethal := false
var tick: int
var actor_id: int
var target_id: int
var skill_id: StringName
var status_id: StringName
var status_title := ""
var status_icon: StringName
var status_tint: Color
var source_skill_id: StringName
var landed := true
var missed := false
var passive := false
var applied := true
var refreshed := false
var mitigations: Array[Dictionary] = []
var skill: String
var kind: StringName
var amount := 0
# Raw shares for a combined periodic hit, before rounding and the HP cap.
var periodic_weights: Dictionary[int, int] = {}
# Resolution snapshots for presentation. A delayed frame may see different HP or statuses.
var contributors := PackedInt32Array()
var stacks_applied := 0
var boosted_heal := false
var transfer_source := -1
var attack_modifier: StringName
var bonus := 0
var manual := false
var guard_used := false
var raw_damage := 0
var overkill := 0
var armor_prevented := 0
var blocked := 0
var protection_source := -1
var guard_blocked := 0
var detail := ""
var energy := 0
var adrenaline := 0


func _init(time: int, actor: int, target: int, title: String, type: StringName, identity: StringName = &"") -> void:
	tick = time
	actor_id = actor
	target_id = target
	skill = title
	status_title = title
	skill_id = identity
	kind = type


func capture_hit(result: HitResult) -> void:
	lethal = result.lethal
	landed = result.landed
	missed = result.missed
	raw_damage = result.raw_damage()
	amount = result.amount
	bonus = result.bonus if landed else 0
	blocked = result.blocked
	armor_prevented = result.armor_prevented
	overkill = result.overkill
	guard_used = result.guard_used
	guard_blocked = result.guard_blocked
	protection_source = result.protection_source
	mitigations = result.mitigations.duplicate(true)


func values() -> Array:
	return [tick, actor_id, target_id, skill, kind, amount, bonus, blocked, armor_prevented, protection_source, guard_blocked, manual, guard_used, detail, energy, adrenaline, landed, activation_id, interrupted_id, binding_id, status_id, applied, refreshed, lethal, origin_id]
