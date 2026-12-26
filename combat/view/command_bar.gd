extends "res://app/screen.gd"

signal requested(hero: int, slot: int, target: int)
signal cancelled(hero: int)
signal focus_requested(id: int)

signal selection_changed

const Inspect = preload("res://app/inspect.gd")
const Icon = preload("res://party/skill_icon.gd")
var state: BattleState
var hero: CombatantState
var _preview_revision := -1
var aiming := -1
var controls: Array[Button] = []
var cancel: Button
var passive_label: Label
var message := ""
var until := 0
var failed := false
var skills := Panel.new()


func fit(width: float) -> void:
	skills.position.x = roundf((width-skills.size.x)*.5)


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	skills.name = "Skills"
	skills.add_theme_stylebox_override("panel",frame(DEEP,EDGE))
	skills.size.x = 244
	skills.position.y = -548
	add_child(skills)
	skills.hide()
	cancel = button(skills,"Cancel","Clear queue",Rect2(8,0,228,34),cancel_selection)
	cancel.focus_mode = FOCUS_NONE
	passive_label = caption(skills, "", Rect2(10, 0, 224, 28), GOLD, 13)
	passive_label.mouse_filter = MOUSE_FILTER_STOP
	passive_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _create_controls(count: int) -> void:
	for control in controls:
		skills.remove_child(control)
		control.queue_free()
	controls.clear()
	for i in count:
		var item := button(skills,"Skill%d" % i,"",Rect2(8,8+i*58,228,54),choose.bind(i))
		item.focus_mode = FOCUS_ALL
		var icon := Icon.new()
		icon.position = Vector2(23,27)
		icon.scale = Vector2(0.83,0.83)
		icon.mouse_filter = MOUSE_FILTER_IGNORE
		item.add_child(icon)
		var title := caption(item,"",Rect2(45,3,148,24),IVORY,14)
		title.clip_text = true
		caption(item,"",Rect2(45,26,179,22),MUTED,13)
		caption(item,str(i+1),Rect2(195,5,23,20),GOLD,13).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		controls.append(item)


func bind(battle: BattleState) -> void:
	skills.hide()
	state = battle
	_create_controls(state.active_capacity)
	message = ""
	select_hero(state.first_living(false).id)


func select_hero(id: int) -> void:
	if id < 0 or id >= state.party_size or not state.units[id].health:
		return
	hero = state.units[id]
	cancel.position.y = 8+hero.definition.priorities.size()*58
	var passive := hero.loadout.passive
	passive_label.visible = passive != null
	if passive:
		passive_label.position.y = cancel.position.y
		passive_label.text = "Passive   ·   " + passive.title
		Inspect.hint(passive_label, passive.title, passive.describe())
		cancel.position.y += 32
	skills.size.y = cancel.position.y+42
	message = ""
	aiming = -1
	selection_changed.emit()
	_preview_revision = -1
	for i in controls.size():
		var item := controls[i]
		item.visible = i < hero.definition.priorities.size()
		if not item.visible:
			continue
		var rule := hero.definition.priorities[i]
		var skill := rule.skill
		item.get_child(0).visual = skill.visual
		item.get_child(0).queue_redraw()
		item.get_child(1).text = skill.title
	refresh()


func refresh() -> void:
	visible = not state.outcome
	if not visible:
		skills.hide()
		aiming = -1
		return
	if hero.health <= 0:
		select_hero(state.first_living(false).id)
		return
	for i in hero.definition.priorities.size():
		var item := controls[i]
		var slot := hero.loadout.get_slot(i)
		var skill := slot.definition
		if _preview_revision != hero.stats.revision:
			var rule := hero.definition.priorities[i]
			Inspect.bind(item, Inspect.Content.describe(skill, hero.definition, rule, rule.manual_only, "Equipped by " + hero.definition.title, hero.stats))
		var cost := PackedStringArray()
		if skill.energy_cost:
			cost.append("%d EN" % skill.energy_cost)
		if skill.adrenaline_cost:
			cost.append("%d ADR" % skill.adrenaline_cost)
		var note := " + ".join(cost) if cost else "Free"
		if slot.remaining:
			var eta := hero.stats.cooldown_seconds(slot.work_remaining)
			note = "%.1fs" % eta if is_finite(eta) else "Paused"
		elif hero.action and hero.action.slot == slot:
			note = "Active"
		if hero.definition.priorities[i].manual_only:
			note += " · Manual"
		item.disabled = not slot.is_ready() or not hero.can_pay(skill) or (hero.action != null and hero.action.slot == slot)
		item.get_child(2).text = note
		item.get_child(2).add_theme_color_override("font_color",ROSE if item.disabled else (GOLD if hero.definition.priorities[i].manual_only else MUTED))
		if aiming == i and item.disabled:
			aiming = -1
			feedback("Skill no longer ready",true)
		var selected := aiming == i or (hero.pending != null and hero.pending.slot == slot)
		if item.get_meta("selected",false) != selected:
			item.set_meta("selected",selected)
			style(item,false,selected)
	_preview_revision = hero.stats.revision
	cancel.disabled = aiming < 0 and not hero.pending
	cancel.text = "Cancel aim" if aiming >= 0 else "Clear queue"
	queue_redraw()


func choose(index: int) -> void:
	if not visible or index < 0 or index >= hero.definition.priorities.size() or controls[index].disabled:
		return
	skills.hide()
	message = ""
	var skill := hero.loadout.get_slot(index).definition
	if not skill.targeting.needs_anchor():
		aiming = -1
		requested.emit(hero.id,index,hero.id)
	else:
		aiming = -1 if aiming == index else index
	refresh()


func click_unit(id: int) -> void:
	if not visible:
		return
	if aiming >= 0:
		requested.emit(hero.id,aiming,id)
	elif id < state.party_size:
		var close := skills.visible and id == hero.id
		select_hero(id)
		skills.visible = not close
	else:
		skills.hide()
		focus_requested.emit(id)


func feedback(text: String, error: bool) -> void:
	message = text
	until = state.tick + 180
	failed = error
	if not error:
		aiming = -1
	queue_redraw()


func cancel_selection() -> void:
	skills.hide()
	if aiming >= 0:
		aiming = -1
		message = ""
	elif hero.pending:
		cancelled.emit(hero.id)
	refresh()


func _draw() -> void:
	if not hero:
		return
	var hint := "%s   ·   %d/%d EN      Click a hero for skills   ·   F1–F3 select   ·   1–9 activate" % [hero.display_name,floori(hero.energy),hero.max_energy]
	var tint := MUTED
	if aiming >= 0:
		var skill := hero.loadout.get_slot(aiming).definition
		hint = "%s   →   Choose %s   ·   Esc cancels" % [skill.title,"an ally" if skill.targets_ally else "an enemy"]
		tint = GOLD
	if message and state.tick < until:
		hint = message + ("   ·   Retry or Esc to cancel" if aiming >= 0 else "")
		tint = ROSE if failed else MINT
	label(182,17,hint,14,tint,false,720)
