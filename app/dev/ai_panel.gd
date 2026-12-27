extends "res://app/screen.gd"

signal closed
signal tools_requested

const Policy = preload("res://app/dev/inspection_policy.gd")
const Setup = preload("res://app/dev/sandbox_setup.gd")
const DESIGN := Vector2(1440,900)
var setup: Setup
var selected := 0
var policy := Policy.new()
var scene = preload("res://app/battle.tscn").instantiate()
var view = scene.get_node("BattleView")
var state: BattleState
var slot := 0
var target := -1
var pinned_target := false
var rebinding := false
var snapshot := {}
var history := false
var accumulator := 0.0
var notice := ""
var surface := Control.new()
var overlay := Control.new()
var picker := OptionButton.new()
var mode: Button
var live: Button
var last: Button
var stop: Button
var step: Button
var order: Button
var rows: Array[Button] = []
var candidates: Array[Button] = []


func _ready() -> void:
	surface.size = DESIGN
	add_child(surface)
	surface.draw.connect(_paint)
	var frame_area := Control.new()
	frame_area.size = Vector2(1000,600)
	surface.add_child(frame_area)
	scene.encounter = setup.snapshot()
	scene.encounter.title = "AI Inspector"
	scene.preview_arena = setup.arenas[setup.arena]
	scene.policy = policy
	scene.battle_created.connect(_reset)
	scene.open_menu.connect(closed.emit)
	scene.edit_party.connect(closed.emit)
	frame_area.add_child(scene)
	scene.set_process(false)
	scene.get_node("Controls/Menu").text = "Tools"
	var menu: Button = scene.get_node("Controls/Menu")
	menu.pressed.disconnect(scene.open_menu.emit)
	menu.pressed.connect(tools_requested.emit)
	scene.get_node("Controls/Party").text = "Setup"
	overlay.size = frame_area.size
	overlay.mouse_filter = MOUSE_FILTER_IGNORE
	overlay.draw.connect(_markers)
	frame_area.add_child(overlay)
	_controls()
	scene.orders.selection_changed.connect(_hero_selected)
	get_viewport().size_changed.connect(_layout)
	_layout()
	_select(selected)


func _layout() -> void:
	fit_screen(DESIGN.y,DESIGN.x)
	surface.position = (size-DESIGN)*0.5


func _draw() -> void:
	box(0,0,size.x,size.y,DEEP)


func _reset(next: BattleState) -> void:
	state = next
	setup.apply(state)
	policy.last.clear()
	policy.manual.clear()
	accumulator = 0
	history = false
	notice = ""
	target = -1
	scene._pause()
	# The restart signal precedes the binding of the new unit cards.
	if picker.is_inside_tree():
		rebinding = true
		_after_restart.call_deferred()


func _after_restart() -> void:
	rebinding = false
	_select(selected)


func _hero_selected() -> void:
	if not rebinding and scene.orders.hero.id != selected:
		_select(scene.orders.hero.id)


func _controls() -> void:
	picker.name = "Unit"
	picker.position = Vector2(1022,69)
	picker.size = Vector2(257,40)
	picker.fit_to_longest_item = false
	style(picker)
	for unit in state.units:
		picker.add_item(("Enemy " if unit.hostile else "Party ")+_name(unit.id))
	picker.item_selected.connect(_select)
	surface.add_child(picker)
	mode = button(surface,"Mode","Auto",Rect2(1290,69,128,40),_toggle_ai)
	mode.tooltip_text = "Manual stops new AI choices for this unit. Current actions finish normally."
	live = button(surface,"Live","Live",Rect2(1022,219,187,37),_history.bind(false))
	last = button(surface,"Last","Last AI choice",Rect2(1219,219,199,37),_history.bind(true))
	last.tooltip_text = "Inspect eligibility at the moment this unit last chose a skill."
	for i in Setup.SLOTS+1:
		var item := button(surface,"Skill%d" % i,"",Rect2(1022,299+i*52,396,47),_slot.bind(i))
		item.alignment = HORIZONTAL_ALIGNMENT_LEFT
		item.add_theme_font_size_override("font_size",14)
		rows.append(item)
	step = button(surface,"Step","Step  +1 tick",Rect2(20,616,154,39),_step)
	step.tooltip_text = "Advance one simulation tick (.)"
	stop = button(surface,"Break","Pause on AI choice",Rect2(186,616,222,39),_toggle_stop)
	stop.toggle_mode = true
	stop.tooltip_text = "Pause after the selected unit chooses a skill. Press Resume to continue."
	order = button(surface,"Order","Queue order",Rect2(1022,814,396,40),_queue,true)
	order.add_theme_stylebox_override("disabled",frame(DEEP,EDGE))
	order.add_theme_color_override("font_disabled_color",IVORY)
	for i in 9:
		var item := button(surface,"Target%d" % i,"",Rect2(20+(i%3)*324,753+floori(i/3.0)*45,315,39),_target.bind(i))
		item.add_theme_font_size_override("font_size",14)
		item.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		candidates.append(item)


func _name(id: int) -> String:
	var unit := state.units[id]
	return "%d  %s" % [id+1-(state.party_size if unit.hostile else 0),unit.display_name]


func _select(index: int) -> void:
	selected = index
	picker.select(index)
	history = false
	notice = ""
	pinned_target = false
	var unit := state.units[index]
	if not unit.hostile and scene.orders.hero != unit:
		scene.orders.select_hero(index)
	var preview := policy.preview(unit,state)
	slot = maxi(0,preview.pick)
	_refresh()


func _toggle_ai() -> void:
	if policy.manual.has(selected):
		policy.manual.erase(selected)
	else:
		policy.manual[selected] = true
	_history(false)


func _toggle_stop() -> void:
	stop.text = "Pause on AI choice" + ("  ✓" if stop.button_pressed else "")
	style(stop,false,stop.button_pressed)


func _history(enabled: bool) -> void:
	history = enabled and policy.last.has(selected)
	notice = ""
	pinned_target = false
	if history:
		slot = policy.last[selected].pick
	_refresh()


func _slot(index: int) -> void:
	slot = index
	pinned_target = false
	notice = ""
	_refresh()


func _target(index: int) -> void:
	pinned_target = true
	target = snapshot.rows[slot].candidates[index].id
	notice = ""
	_refresh()


func _queue() -> void:
	var reason: String = scene.battle.queue_order(selected,slot,target)
	notice = reason
	view.refresh(scene.battle.events)
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.keycode == KEY_PERIOD and event.pressed and not event.echo:
		get_viewport().set_input_as_handled()
		_step()


func _step() -> void:
	if state.outcome: return
	if not scene.paused: scene._pause()
	_tick()
	if not scene.paused and not state.outcome: scene._pause()
	_refresh()


func _tick() -> bool:
	var before := state.tick
	scene.paused = false
	scene._process(1.0/(BattleState.HZ*scene.speed))
	var chosen: bool = policy.last.has(selected) and policy.last[selected].tick > before
	if chosen and stop.button_pressed:
		history = true
		slot = policy.last[selected].pick
		pinned_target = false
		notice = ""
		if not state.outcome: scene._pause()
	return chosen and stop.button_pressed


func _process(delta: float) -> void:
	if state.outcome:
		scene._process(delta)
	elif not scene.paused:
		accumulator += minf(delta,0.25)*BattleState.HZ*scene.speed
		if not stop.button_pressed:
			var ticks := floori(accumulator)
			accumulator -= ticks
			scene._process(float(ticks)/(BattleState.HZ*scene.speed))
		while accumulator >= 1 and not state.outcome:
			accumulator -= 1
			if _tick():
				accumulator = 0
				break
	_refresh()


func _highlight(item: Button, active: bool, color := IVORY) -> void:
	if item.get_meta("highlight",false) != active:
		item.set_meta("highlight",active)
		style(item,false,active)
	if item.get_theme_color("font_color") != color:
		item.add_theme_color_override("font_color",color)


func _refresh() -> void:
	if history and not policy.last.has(selected): history = false
	var actor := state.units[selected]
	snapshot = policy.last[selected] if history else policy.preview(actor,state)
	mode.text = "Manual" if policy.manual.has(selected) else "Auto"
	mode.disabled = not state.outcome.is_empty() or not actor.health
	last.disabled = not policy.last.has(selected)
	step.disabled = not state.outcome.is_empty()
	_highlight(live,not history)
	_highlight(last,history)
	for i in rows.size():
		var item := rows[i]
		item.visible = i < snapshot.rows.size()
		if not item.visible: continue
		var data: Dictionary = snapshot.rows[i]
		var note: String = data.note
		if i == snapshot.pick:
			note = "→ " + _name(data.target)
			if data.targets.size() > 1: note = "→ %d targets" % data.targets.size()
		item.text = "  %d   %s    ·    %s" % [i+1,data.name,note]
		item.tooltip_text = data.name+"   ·   "+data.note+"\n"+data.cost
		item.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_highlight(item,i == slot,MINT if i == snapshot.pick else IVORY)
	var row: Dictionary = snapshot.rows[slot]
	if not pinned_target:
		target = row.target if row.target >= 0 else row.candidates[0].id
	for i in candidates.size():
		var item := candidates[i]
		item.visible = i < row.candidates.size()
		if not item.visible: continue
		var c: Dictionary = row.candidates[i]
		var verdict: String = c.reason if c.reason else ("Preferred" if c.id == row.target else "Eligible")
		item.text = _name(c.id)+"   ·   "+verdict
		item.tooltip_text = "%s   ·   %d / %d HP\n%s" % [_name(c.id),c.hp,c.max_hp,verdict]
		_highlight(item,c.id == target,MUTED if c.reason else MINT)
	order.disabled = history or not state.outcome.is_empty() or not actor.health
	var skill := actor.loadout.get_slot(slot).definition
	var destination := _name(target)
	if skill.targeting.pattern == TargetSelector.Pattern.SELF: destination = "Self"
	elif skill.targeting.pattern == TargetSelector.Pattern.ALL: destination = skill.targeting.label(skill.targets_ally)
	order.text = "Return to Live to issue orders" if history else "Queue   ·   %s   →   %s" % [row.name,destination]
	order.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	surface.queue_redraw()
	overlay.queue_redraw()


func _markers() -> void:
	if not snapshot: return
	var row: Dictionary = snapshot.rows[slot]
	var origin: Vector2 = view.cards[selected].actor.global_position
	origin = overlay.get_global_transform().affine_inverse()*origin
	overlay.draw_arc(origin,20,0,TAU,40,GOLD,2,true)
	var action := state.units[selected].action
	if not history and action:
		for id in action.target_ids:
			var recipient: Vector2 = overlay.get_global_transform().affine_inverse()*view.cards[id].actor.global_position
			overlay.draw_line(origin,recipient,Color(GOLD,0.75),2,true)
	for id in row.eligible:
		var point: Vector2 = overlay.get_global_transform().affine_inverse()*view.cards[id].actor.global_position
		var chosen: bool = id in row.targets
		overlay.draw_arc(point,15,0,TAU,40,MINT if chosen else BLUE,2,true)
		if chosen and id != selected:
			overlay.draw_dashed_line(origin,point,Color(MINT,0.85),2,8,true)


func _paint() -> void:
	if not snapshot: return
	var actor := state.units[selected]
	surface.draw_rect(Rect2(1000,0,440,900),PANEL)
	surface.draw_line(Vector2(1000,0),Vector2(1000,900),EDGE,1)
	_text(1022,43,"AI & Skill Priority",26,GOLD,true)
	_text(1022,139,"%d / %d HP     ·     %d EN     ·     %d ADR" % [actor.health,actor.max_health,actor.energy,actor.adrenaline],16,IVORY)
	var activity := "Ready"
	if actor.action:
		activity = "%s  →  %s   ·   %.2f s" % [actor.action.skill.title,_name(actor.action.target_id),float(actor.action.due-state.tick)/BattleState.HZ]
	elif not actor.health: activity = "Defeated"
	elif actor.delays: activity = "Aftercast"
	_text(1022,168,activity,16,MINT)
	_text(1022,195,"Queued   ·   "+actor.pending.slot.definition.title+" → "+_name(actor.pending.target_id) if actor.pending else "No queued order",14,MUTED)
	_text(1022,285,("CHOICE" if history else "ELIGIBILITY")+"    ·    TICK %d" % snapshot.tick,14,GOLD)
	_text(1022,795,"Choose a skill here, then a target below the arena.",14,MUTED)
	_text(1022,880,notice,15,ROSE)
	var row: Dictionary = snapshot.rows[slot]
	_text(430,642,"Tick %d    ·    %.2f s    ·    %s" % [state.tick,float(state.tick)/BattleState.HZ,state.outcome if state.outcome else ("Paused" if scene.paused else "Playing")],17,IVORY)
	_text(20,687,"%s    ·    %s    ·    %s" % [row.name,row.cost,row.note],19,GOLD,true)
	var ranking: String = row.ranking
	if snapshot.focus >= 0 and "party focus" in ranking:
		ranking = ranking.replace("party focus","focus on "+_name(snapshot.focus))
	_text(20,716,"Rule    ·    "+(row.rule if row.rule else "No extra condition")+"      /      Target ranking    ·    "+ranking,15,IVORY)
	_text(20,741,"Gold   Selected unit and active action      ·      Blue   Eligible      ·      Green   Preferred targets",14,MUTED)


func _text(x: int, y: int, text: String, px: int, tint: Color, fancy := false) -> void:
	surface.draw_string(serif if fancy else ThemeDB.fallback_font,Vector2(x,y),text,HORIZONTAL_ALIGNMENT_LEFT,(1424 if x > 1000 else 980)-x,px,tint)
