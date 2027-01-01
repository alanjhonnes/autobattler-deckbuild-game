@tool
class_name VisualEffectDispatcher
extends RefCounted

## Bind once per encounter. IDs are local to their content type. A weapon
## replacement changes the hit, but the original skill still owns its cues.
const Cue = preload("res://combat/view/presentation_cue.gd")
var styles: Array[Dictionary] = []
var profiles: Array[Dictionary] = []
var bindings: Array[Dictionary] = []
var statuses := {}
var passives := {}
var empowered := {}
var _seen := {}
var _applications := {}
var _tick := -1
var _contacts := {}
var _live := {}

func bind(battle: BattleState) -> void:
	styles.clear()
	profiles.clear()
	bindings.clear()
	statuses.clear()
	passives.clear()
	empowered.clear()
	_contacts.clear()
	_seen.clear()
	_applications.clear()
	_live.clear()
	for unit in battle.units:
		var visuals := {}
		var authored := {}
		var slots := {}
		for slot in unit.loadout.slots:
			var skill := slot.definition
			authored[skill.id] = skill.visual
			visuals[skill.id] = SkillVisual.for_skill(skill,unit.definition)
			slots[slot.binding_id] = slot
			for effect in skill.all_effects():
				for status in effect.referenced_statuses():
					if not status: continue
					_register(status)
					if status.category == StatusDefinition.Category.CURSE:
						visuals[status.id] = skill.visual
		for instance in unit.statuses: _register(instance.definition)
		var passive := unit.loadout.passive
		if passive:
			passives[passive.id] = passive.visual
			for rule in passive.reactions:
				for effect in rule.effects: _register_effect(effect)
		styles.append(visuals)
		profiles.append(authored)
		bindings.append(slots)

func _register(status: StatusDefinition) -> void:
	if not status or statuses.has(status.id): return
	statuses[status.id] = status
	for rule in status.reactions:
		for effect in rule.effects: _register_effect(effect)

func _register_effect(effect: SkillEffect) -> void:
	for status in effect.referenced_statuses(): _register(status)
	for child in effect.children(): _register_effect(child)

func profile(event: BattleEvent, state: BattleState, authored := false) -> SkillVisual:
	if event.origin == BattleEvent.Origin.PASSIVE or event.passive:
		return passives.get(event.emitter_id if event.emitter_id else event.skill_id)
	if event.origin in [BattleEvent.Origin.STATUS,BattleEvent.Origin.EMPOWERMENT] or event.kind in [BattleEvent.GRANT,BattleEvent.REFRESH]:
		var definition: StatusDefinition = statuses.get(event.emitter_id if event.emitter_id else event.status_id)
		if definition and definition.visual: return definition.visual
		if event.origin != BattleEvent.Origin.SKILL: return null
	var id := event.actor_id
	if id < 0 or id >= styles.size(): return null
	var slot: SkillSlotState = bindings[id].get(event.binding_id) if event.binding_id else null
	if slot and slot.definition.id == event.skill_id:
		return slot.definition.visual if authored else SkillVisual.for_skill(slot.definition,state.units[id].definition)
	return profiles[id].get(event.skill_id) if authored else styles[id].get(event.skill_id)

func dispatch(event: BattleEvent, field) -> void:
	if _tick != event.tick:
		_tick = event.tick
		_contacts.clear()
	if event.kind == BattleEvent.CONSUME and event.activation_id:
		var grant: EmpowermentDefinition = statuses.get(event.status_id)
		if grant and grant.empowered_visual:
			if not empowered.has(event.activation_id): empowered[event.activation_id] = []
			empowered[event.activation_id].append(grant.empowered_visual)
	var data := profile(event,field.state,true)
	var replaced := false
	if data:
		for cue in data.cues:
			if not cue.matches(event): continue
			if cue.visual and cue.replace_default: replaced = true
			if not _accept(event,cue): continue
			if cue.audio_family: field.audio_cues.append(cue)
			if cue.visual:
				field.contact(event,cue.visual,cue.unit(event,cue.anchor),cue.unit(event,cue.source),BattleState.ticks(cue.delay))
	if replaced or not event.applied or event.missed: return
	if event.attack_modifier:
		var modifier: StatusDefinition = statuses.get(event.attack_modifier)
		if modifier and modifier.visual:
			field.contact(event,modifier.visual,event.target_id,event.actor_id,0)
	match event.kind:
		BattleEvent.INDIRECT_DAMAGE:
			if not data or not data.on_hit_feedback or event.amount <= 0: return
		BattleEvent.APPLY_STACK:
			# Prominent standalone applications get one impact per activation.
			var status: StatusDefinition = statuses.get(event.status_id)
			if not status or not (status.prominent or (data and data.on_hit_feedback and event.origin == BattleEvent.Origin.STATUS)): return
			var key := [event.activation_id,event.actor_id,event.target_id,event.status_id,event.emitter_id]
			if _contacts.has(key): return
			_contacts[key] = true
		BattleEvent.PERIODIC_DAMAGE:
			var key := [event.target_id,event.status_id if event.status_id else event.skill_id]
			if _contacts.has(key): return
			_contacts[key] = true
		BattleEvent.INTERRUPT, BattleEvent.HIT:
			var key := [event.activation_id,event.actor_id,event.target_id,event.skill_id]
			if event.kind == BattleEvent.INTERRUPT: _contacts[key] = true
			elif _contacts.has(key): return
		BattleEvent.HEAL, BattleEvent.PROTECT, BattleEvent.STATUS, BattleEvent.CLEANSE, BattleEvent.GRANT, BattleEvent.REFRESH, BattleEvent.DEFEAT:
			pass
		_: return
	field.contact(event,profile(event,field.state),event.target_id,event.actor_id,0)

func _accept(e: BattleEvent, cue: Cue) -> bool:
	if cue.scope == Cue.Scope.EVENT: return true
	var id := e.activation_id if e.activation_id else -e.tick-1
	var key := [cue,id,e.actor_id]
	match cue.scope:
		Cue.Scope.RECIPIENT: key.append(e.target_id)
		Cue.Scope.APPLICATION:
			var owner := e.application_owner_id if e.application_owner_id >= 0 else e.target_id
			key = [cue,owner,e.status_id,e.application_version]
			if _applications.has(key): return false
			_applications[key] = true
			return true
		Cue.Scope.TICK_RECIPIENT: key = [cue,e.tick,e.target_id]
	if cue.scope == Cue.Scope.TICK_RECIPIENT:
		if _contacts.has(key): return false
		_contacts[key] = true
		return true
	if _seen.has(key): return false
	_seen[key] = id
	return true

func attach(ctx: VisualEffectContext, id: int) -> void:
	if empowered.has(id): ctx.overlays.assign(empowered[id])

func prune(state: BattleState) -> void:
	if _applications.is_empty() and empowered.is_empty() and _seen.is_empty(): return
	for key in _applications.keys():
		var present := false
		if key[1] >= 0 and key[1] < state.units.size():
			for stack in state.units[key[1]].statuses:
				if stack.version == key[3] and stack.definition.id == key[2]:
					present = true
					break
		if not present: _applications.erase(key)
	if empowered.is_empty() and _seen.is_empty(): return
	_live.clear()
	for unit in state.units:
		if unit.action: _live[unit.action.activation_id] = true
	for id in empowered.keys():
		if not _live.has(id): empowered.erase(id)
	for key in _seen.keys():
		if not _live.has(_seen[key]): _seen.erase(key)
