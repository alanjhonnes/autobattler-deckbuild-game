extends "res://app/screen.gd"

signal requested(hero: int, slot: int, target: int)
signal cancelled(hero: int)
signal focus_requested(id: int)

signal selection_changed

const Inspect = preload("res://app/inspect.gd")
const Icon = preload("res://party/skill_icon.gd")
var state: BattleState
var hero: CombatantState
var aiming := -1
var controls: Array[Button] = []
var cancel: Button
var message := ""
var until := 0
var failed := false


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	for i in 5:
		var item := button(self,"Skill%d" % i,"",Rect2(182+i*181,634,175,54),choose.bind(i))
		item.focus_mode = FOCUS_ALL
		var icon := Icon.new()
		icon.position = Vector2(23,27)
		icon.scale = Vector2(0.83,0.83)
		icon.mouse_filter = MOUSE_FILTER_IGNORE
		item.add_child(icon)
		caption(item,"",Rect2(45,3,129,24),IVORY,14)
		caption(item,"",Rect2(45,26,129,22),MUTED,13)
		controls.append(item)
	cancel = button(self,"Cancel","Clear queue",Rect2(1092,634,163,54),cancel_selection)
	cancel.focus_mode = FOCUS_NONE


func bind(battle: BattleState) -> void:
	state = battle
	message = ""
	select_hero(state.first_living(false).id)


func select_hero(id: int) -> void:
	if id < 0 or id >= state.party_size or not state.units[id].health:
		return
	hero = state.units[id]
	message = ""
	aiming = -1
	selection_changed.emit()
	for i in controls.size():
		var item := controls[i]
		item.visible = i < hero.definition.priorities.size()
		if not item.visible:
			continue
		var rule := hero.definition.priorities[i]
		var skill := rule.skill
		item.get_child(0).id = skill.id
		item.get_child(0).queue_redraw()
		item.get_child(1).text = skill.title
		Inspect.bind(item,Inspect.Content.describe(skill,hero.definition,rule,rule.manual_only,"Equipped by " + hero.definition.title))
	refresh()


func refresh() -> void:
	visible = not state.outcome
	if not visible:
		aiming = -1
		return
	if hero.health <= 0:
		select_hero(state.first_living(false).id)
		return
	for i in hero.definition.priorities.size():
		var item := controls[i]
		var slot := hero.loadout.get_slot(i)
		var skill := slot.definition
		var cost := PackedStringArray()
		if skill.energy_cost:
			cost.append("%d EN" % skill.energy_cost)
		if skill.adrenaline_cost:
			cost.append("%d ADR" % skill.adrenaline_cost)
		var note := " + ".join(cost) if cost else "Free"
		if slot.remaining:
			note = "%.1fs" % (slot.remaining/60.0)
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
	cancel.disabled = aiming < 0 and not hero.pending
	cancel.text = "Cancel aim" if aiming >= 0 else "Clear queue"
	queue_redraw()


func choose(index: int) -> void:
	if not visible or index < 0 or index >= hero.definition.priorities.size() or controls[index].disabled:
		return
	message = ""
	var skill := hero.loadout.get_slot(index).definition
	if skill.pattern in [SkillDefinition.Pattern.SELF, SkillDefinition.Pattern.ALL]:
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
		select_hero(id)
	else:
		focus_requested.emit(id)


func feedback(text: String, error: bool) -> void:
	message = text
	until = state.tick + 180
	failed = error
	if not error:
		aiming = -1
	queue_redraw()


func cancel_selection() -> void:
	if aiming >= 0:
		aiming = -1
		message = ""
	elif hero.pending:
		cancelled.emit(hero.id)
	refresh()


func _draw() -> void:
	if not hero:
		return
	label(26,653,hero.display_name,20,GOLD,true)
	label(26,678,"F%d    ·    Skills 1–5" % (hero.id+1),14,MUTED)
	var hint := "Click a hero or use F1–F3 to switch   ·   Select a skill to give an order"
	var tint := MUTED
	if aiming >= 0:
		var skill := hero.loadout.get_slot(aiming).definition
		hint = "%s   →   Choose %s   ·   Esc cancels" % [skill.title,"an ally" if skill.targets_ally else "an enemy"]
		tint = GOLD
	if message and state.tick < until:
		hint = message + ("   ·   Retry or Esc to cancel" if aiming >= 0 else "")
		tint = ROSE if failed else MINT
	label(182,707,hint,14,tint)
