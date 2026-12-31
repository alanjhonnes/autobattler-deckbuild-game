extends "res://combat/view/ink.gd"

@onready var feedback := get_node("/root/Feedback")
var charge_player := AudioStreamPlayer.new()
var charge_progress := -1.

const CARD := preload("res://combat/view/combatant_view.tscn")
signal focus_requested(id: int)

var depth_order: Array[Control] = []
var tints: Array[Color] = []
var cards: Array[Control] = []
var history: Array[BattleEvent] = []
var cursor := 0
var state: BattleState
var scroll := 0
var previous: Dictionary
var enemy_level := 1
var progress_info := {}
var banner := ""
var reward_text := ""
var save_error := false
var stage_index := 0
var stage_count := 0
var next_title := ""
var walking := false
var header_zoom := 1.
var hud_width := 1280.
var focus_bounds := Rect2()
var discoveries: Array[SkillDefinition] = []
var discovery_tints: Array[Color] = []
var notification_time := 0.
var notice_icon := preload("res://party/skill_icon.gd").new()


func notify_discovery(skill: SkillDefinition, tint: Color) -> void:
	discoveries.append(skill)
	discovery_tints.append(tint)
	if discoveries.size() == 1:
		_next_notice()


func _next_notice() -> void:
	notice_icon.visible = not discoveries.is_empty()
	if notice_icon.visible:
		notification_time = 2.4
		notice_icon.visual = discoveries[0].visual
		notice_icon.queue_redraw()
	set_process(notice_icon.visible)
	queue_redraw()


func _process(delta: float) -> void:
	notification_time -= delta
	if notification_time <= 0 and discoveries:
		discoveries.pop_front()
		discovery_tints.pop_front()
		_next_notice()


func _layout() -> void:
	# Keep the 16:9 composition and extend the camera on wider displays.
	var header := roundf(minf(size.y/12.,size.x*.054))
	header_zoom = header/76.
	notice_icon.scale = Vector2.ONE*.73*header_zoom
	notice_icon.position = Vector2(381+(size.x/header_zoom-1280)*.46,21)*header_zoom
	var meter: int = $Performance.meter_height()
	var ui := minf((size.y-header)/(560.+meter),size.x/1280.)
	var height := size.y-header-roundf(meter*ui)
	var field := Rect2(0,header,size.x,height)
	$Arena.fit(field)
	var zoom: float = $Arena.zoom
	var previous_offset: Vector2 = $Field/Actors.position
	$Field.position = field.position
	$Field.scale = Vector2.ONE*zoom
	$Field.size = field.size/zoom
	$Field/Foreground.size = $Field.size
	for layer in [$Field/Ambient,$Field/Ground,$Field/Actors,$Field/Near,$Field/Projectiles,$Field/Bursts]:
		layer.position = Vector2($Arena.margin,$Arena.vertical_margin-76)
	$Units.position = field.position
	$Units.size = field.size
	$Units.clip_contents = true
	hud_width = size.x/ui
	for panel in [$Orders,$Performance,$Result]:
		panel.position = Vector2(0,field.end.y)
		panel.scale = Vector2.ONE*ui
		panel.queue_redraw()
	$Orders.fit(hud_width)
	$Performance.panel_width = hud_width
	for card in cards:
		card.align_overlay()
		card.queue_redraw()
	if state:
		for i in $Field.lit:
			$Field.lights[i].position += $Field/Actors.position-previous_offset
		$Field.redraw_layers()
	queue_redraw()


func _ready() -> void:
	charge_player.bus = &"Combat"
	charge_player.stream = feedback.streams.charge
	add_child(charge_player)
	add_child(notice_icon)
	notice_icon.mouse_filter = MOUSE_FILTER_IGNORE
	notice_icon.hide()
	set_process(false)
	resized.connect(_layout)
	_layout()
	$Performance.mode_changed.connect(_performance_changed)
	$Result.draw.connect(_result)
	$Orders.focus_requested.connect(focus_requested.emit)
	$Orders.selection_changed.connect(_show_selection)


func _performance_changed() -> void:
	$Orders.unit_details = $Performance.current_tab == $Performance.Tab.UNIT
	$Orders.queue_redraw()
	queue_redraw()


func _show_selection() -> void:
	for card in cards:
		card.selected = card.unit == $Orders.hero
		if card.selected:
			$Performance.select_card(card)
		card.get_node("Overlay").queue_redraw()


func set_stage(index: int, route: Array[EncounterDefinition], level = null) -> void:
	stage_index = index
	stage_count = route.size()
	next_title = route[index+1].title if index+1 < stage_count else ""
	walking = false
	$Arena.mount(level)
	$Arena.advance_to(index)


func travel(progress: float, elapsed := 0.0) -> void:
	var in_transit := progress < 1.0
	if walking != in_transit:
		walking = in_transit
		queue_redraw()
	var distance := smoothstep(0.0,1.0,progress)
	$Arena.advance_to(stage_index-1+distance)
	for card in cards:
		card.travel(distance)
	$Field.walk(progress,elapsed)


func finish(delta: float) -> void:
	$Field.finish(delta)
	for card in cards:
		card.finish(delta)


func bind(battle: BattleState, last_result: Dictionary = {}) -> void:
	charge_player.stop()
	charge_progress = -1.
	previous = last_result
	for card in cards:
		$Field/Actors.remove_child(card.actor)
		card.actor.queue_free()
		$Units.remove_child(card)
		card.queue_free()
	cards.clear()
	depth_order.clear()
	tints.clear()
	state = battle
	$Orders.bind(state)
	history.clear()
	cursor = 0
	scroll = 0
	var enemies := state.units.size() - state.party_size
	var places: Array[Vector2] = $Arena.formation(state)
	for unit in state.units:
		var card := CARD.instantiate()
		$Units.add_child(card)
		card.grid = enemies > 3 if unit.hostile else state.party_size > 3
		card.compact = (unit.hostile and enemies > 1) or card.grid
		var color: Color = unit.definition.appearance.tint if unit.definition.appearance else (PURPLE if unit.hostile else GOLD)
		tints.append(color)
		$Field/Actors.add_child(card.actor)
		card.bind(unit,places[unit.id])
		card.actor.on_water = $Arena.level.reflections
		cards.append(card)
	depth_order.assign(cards)
	depth_order.sort_custom(func(a, b): return places[a.unit.id].y > places[b.unit.id].y)
	for card in depth_order:
		$Field/Actors.move_child(card.actor, 0)
	_show_selection()
	$Field.bind(state,cards,$Arena)
	for card in cards:
		card.skill_styles = $Field.styles
	$Performance.bind(state,tints)
	_layout()
	queue_redraw()
	$Result.queue_redraw()


# Share one rising hum between simultaneous casters. The visual charges already
# exclude cancelled, interrupted and completed actions.
func _sync_charge() -> void:
	charge_progress = -1.
	if not state.outcome:
		for charge in $Field.charges:
			if charge.casting and charge.style.cast_audio:
				charge_progress = maxf(charge_progress,charge.progress)
	if charge_progress < 0.:
		if charge_player.playing:
			charge_player.stop()
		return
	charge_player.volume_db = lerpf(-23.,-12.,charge_progress)
	charge_player.pitch_scale = lerpf(.86,1.24,charge_progress)
	if not feedback.silent and not charge_player.playing:
		charge_player.play()

func _sound(event: BattleEvent, lethal: bool) -> void:
	var style: SkillVisual = $Field.dispatcher.profile(event,state)
	for cue in $Field.audio_cues:
		if cue.audio_family in [&"fire",&"frost",&"shadow",&"ward",&"cast"]: feedback.play("cast",String(cue.audio_family))
		elif cue.audio_family == &"claw": feedback.play("blade","claw")
		elif cue.audio_family != &"heal" or event.amount > 0: feedback.play(String(cue.audio_family))
	if $Field.audio_cues or not event.applied: return
	var magic := style != null and style.cast_audio
	if magic and event.kind in [BattleEvent.HIT,BattleEvent.HEAL,BattleEvent.PROTECT,BattleEvent.STATUS,BattleEvent.CLEANSE]:
		var basic := state.units[event.actor_id].definition.basic_attack
		if basic and basic.id == event.skill_id:
			var weapon := state.units[event.actor_id].definition.equipment
			feedback.play("bolt",str(WeaponDefinition.Shape.find_key(weapon.shape)).to_lower())
		else:
			feedback.play("cast",String(style.audio_family))
	match event.kind:
		BattleEvent.INTERRUPT:
			feedback.play("interrupt")
		BattleEvent.HEAL:
			if event.amount > 0:
				feedback.play("heal")
		BattleEvent.HIT:
			if lethal:
				return
			if event.blocked or event.guard_used:
				feedback.play("block")
			elif not magic and event.actor_id >= 0 and event.amount > 0:
				if style and style.audio_family == &"bow":
					feedback.play("bow")
				elif style and style.audio_family == &"claw":
					feedback.play("blade","claw")
				elif event.bonus or (style and style.audio_family == &"heavy"):
					feedback.play("heavy")
				else:
					feedback.play("blade")

func refresh(events: Array[BattleEvent], update_orders := true) -> void:
	var last_event: BattleEvent = events.back() if not events.is_empty() else null
	while cursor < events.size():
		var event := events[cursor]
		cursor += 1
		$Field.react(event)
		if not event.applied:
			_sound(event,false)
			# Rejections belong in the log without success cues, popups or metrics.
			history.append(event)
			if scroll > 0: scroll += 1
			continue
		$Performance.metrics.record(event)
		var lethal := (last_event.kind == BattleEvent.END and state.outcome == "Victory"
			and event.tick == last_event.tick and event.target_id == last_event.target_id)
		_sound(event,lethal)
		if event.actor_id >= 0: cards[event.actor_id].react(event)
		if event.target_id >= 0 and event.actor_id != event.target_id: cards[event.target_id].react(event)
		if event.kind == BattleEvent.DROPPED:
			$Orders.feedback(state.units[event.actor_id].display_name + "   ·   " + event.skill + "   ·   " + event.detail, true)
		if event.kind == BattleEvent.START and not event.manual and not event.detail and event.energy == 0 and event.adrenaline == 0:
			continue
		history.append(event)
		if scroll > 0:
			scroll += 1
	$Performance.queue_redraw()
	# Isolated previews have no command bar or replacement hero after defeat.
	if update_orders:
		$Orders.refresh()
	for card in cards: card.warning = false
	for caster in state.units:
		var cast := caster.action
		if not caster.hostile or not cast or cast.skill.timing != SkillDefinition.Timing.CAST: continue
		var progress := float(state.tick-cast.started)/maxi(1,cast.due-cast.started)
		cards[caster.id].warn(progress)
		for id in cast.target_ids: cards[id].warn(progress)
	for card in cards:
		card.refresh(state)
	$Performance.refresh_unit_icons()
	$Field.refresh()
	_sync_charge()
	queue_redraw()
	$Result.queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if state.focus_id >= 0 and focus_bounds.has_point(event.position/header_zoom):
			focus_requested.emit(-1)
			return
		for card in depth_order:
			if card.is_unit_at(event.position):
				$Orders.click_unit(card.unit.id)
				return
		$Orders.skills.hide()
	if event is InputEventMouseButton and event.pressed and event.position.y > $Performance.position.y:
		if event.button_index not in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			return
		if $Performance.current_tab == $Performance.Tab.UNIT:
			$Performance.scroll_unit(-1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
		elif $Performance.showing_log:
			scroll = clampi(scroll + (1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1),0,maxi(0,history.size()-_rows()))
			queue_redraw()


func _rows() -> int:
	return (3 if not state.outcome else 4) + floori(($Performance.meter_height()-100)/22.0)


func _description(event: BattleEvent) -> String:
	var name := state.units[event.target_id].display_name
	if not event.applied: return "%s unchanged on %s" % [event.status_title,name]
	if event.refreshed and event.kind != BattleEvent.REFRESH: return "%s refreshed on %s" % [event.status_title,name]
	match event.kind:
		BattleEvent.GRANT,BattleEvent.REFRESH:
			return "%s %s on %s · %d uses" % [event.status_title,"refreshed" if event.refreshed else "granted",name,event.amount]
		BattleEvent.CONSUME:
			return "%s used %s · %d left" % [event.skill,event.status_title,event.amount]
		BattleEvent.GRANT_EXPIRED:
			return "%s expires on %s" % [event.status_title,name]
		BattleEvent.PASSIVE:
			return event.skill + "   ·   " + event.detail
		BattleEvent.QUEUED:
			return "Queued " + event.skill + " → " + (event.detail if event.detail else name)
		BattleEvent.DROPPED:
			return event.skill + " skipped   ·   " + event.detail
		BattleEvent.START:
			if event.detail:
				return event.skill + " charging   ·   " + event.detail
			var costs := PackedStringArray()
			if event.energy:
				costs.append("%d energy" % event.energy)
			if event.adrenaline:
				costs.append("%d adrenaline" % event.adrenaline)
			var prefix := "Manual   ·   " if event.manual else ""
			return prefix + event.skill + " begins" + ("   ·   Spent " + " + ".join(costs) if costs else "")
		BattleEvent.HIT:
			if event.missed:
				return "%s misses %s" % [event.skill,name]
			if not event.landed and event.blocked:
				return "%s blocks %s (%d damage)" % [name, event.skill, event.blocked]
			var description := "%s hits %s for %d" % [event.skill,name,event.amount]
			if event.blocked:
				description += "   ·   %d blocked" % event.blocked + (" by " + ", ".join(event.mitigations.map(func(m: Dictionary): return m.status_title)))
			if event.armor_prevented:
				description += "   ·   %d absorbed by armor" % event.armor_prevented
			if event.bonus:
				description += "   ·   +%d bonus" % event.bonus
			if event.detail:
				description += "   ·   %s consumed" % event.detail
			return description
		BattleEvent.HEAL:
			return "%s restores %d HP to %s" % [event.skill,event.amount,name]
		BattleEvent.PROTECT:
			return "%s protects %s   ·   −%d damage per hit" % [event.status_title,name,event.amount]
		BattleEvent.EXPIRE:
			return "%s expires on %s" % [event.skill,name]
		BattleEvent.APPLY_STACK:
			return "%s applied to %s   ·   ×%d" % [event.status_title,name,event.amount]
		BattleEvent.STACKS_CONSUMED:
			return "%s consumes %d %s on %s" % [event.skill,event.amount,event.status_title,name]
		BattleEvent.PERIODIC_DAMAGE, BattleEvent.INDIRECT_DAMAGE:
			return "%s deals %d damage to %s" % [event.status_title,event.amount,name]
		BattleEvent.CLEANSE:
			return "%s removes %d %s stacks from %s" % [event.skill,event.amount,CleanseEffect.category_name(event.category if event.category >= 0 else StatusDefinition.Category.AILMENT),name]
		BattleEvent.INTERRUPT:
			return "%s interrupts %s’s %s" % [event.skill,name,event.detail]
		BattleEvent.STATUS:
			return "%s applied to %s" % [event.detail,name] + ("   ·   " + event.skill if event.passive else "")
		BattleEvent.DEFEAT:
			return name + " defeated"
		BattleEvent.CANCEL:
			return event.skill + " cancelled"
	return event.skill


func _result() -> void:
	var center := (hud_width-1280)*.5
	var top: float = ($Field.position.y-$Result.position.y)/$Result.scale.y-76
	if state != null and not state.outcome.is_empty():
		$Result.draw_set_transform(Vector2(center,top))
		var height := 100 if previous.is_empty() else 130
		$Result.box(422,85,436,height,Color("0b1022ee"))
		$Result.draw_rect(Rect2(422,85,436,height),GOLD,false,1)
		var title := state.outcome
		var note := "Battle complete   ·   R to restart"
		if stage_count > 1:
			if state.outcome == "Defeat":
				note = "Route ended   ·   R to restart"
			elif next_title:
				title = "Encounter cleared"
				note = "Next   ·   " + next_title
			else:
				title = "Route complete"
				note = "%d victories   ·   R to restart" % stage_count
		if banner:
			if state.outcome == "Defeat":
				note = banner.capitalize() + " ended"
			elif next_title:
				title = "Fight cleared"
			else:
				title = "Location cleared"
				note = "%d fights won" % stage_count
		if banner and reward_text:
			title = state.outcome
			note = reward_text
		$Result.label(422,126,title,32,GOLD,true,436,HORIZONTAL_ALIGNMENT_CENTER)
		$Result.label(422,155,note,15,IVORY,false,436,HORIZONTAL_ALIGNMENT_CENTER)
		if previous:
			$Result.box(444,170,392,1,LINE)
			var last := "Previous   ·   %s   ·   %.2f s   ·   %.1f DPS" % [previous.outcome,previous.seconds,previous.dps]
			var last_width := ThemeDB.fallback_font.get_string_size(last,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x
			UnitStats.draw($Result,"DPS",628-last_width/2,180,20)
			$Result.label(434,197,last,16,MINT,false,436,HORIZONTAL_ALIGNMENT_CENTER)


func _fight_progress(center: float) -> void:
	# Keep long routes clear of the combat clock.
	var spacing := minf(44.0,306.0/maxi(1,stage_count-1))
	var first := center-spacing*(stage_count-1)*0.5
	for i in stage_count:
		var pos := Vector2(first+spacing*i,37)
		var cleared := i<stage_index or (i==stage_index and state.outcome=="Victory")
		var active := i==stage_index and not cleared
		var color := MINT if cleared else GOLD if active else Color("4c6682")
		if i:
			draw_line(pos-Vector2(spacing-15,0),pos-Vector2(15,0),color,2,true)
		draw_circle(pos,15,color if active else Color("162538"),true,-1,true)
		draw_circle(pos,15,color,false,1.5,true)
		if cleared:
			draw_polyline(PackedVector2Array([pos+Vector2(-6,0),pos+Vector2(-2,5),pos+Vector2(7,-5)]),MINT,2.5,true)
		else:
			label(pos.x-15,pos.y+5,str(i+1),15,Color("0b1524") if active else MUTED,false,30,HORIZONTAL_ALIGNMENT_CENTER)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("0d1423"))
	draw_set_transform(Vector2.ZERO,0,Vector2.ONE*header_zoom)
	var head_width := size.x/header_zoom
	if state == null:
		return
	box(0,75,head_width,1,Color("756042"))
	diamond(47,37,21,GOLD)
	diamond(47,37,17,Color("0d1423"))
	for d in [-1,1]:
		draw_line(Vector2(47-9*d,47),Vector2(47+9*d,27),IVORY,3,true)
		draw_line(Vector2(47-9*d,39),Vector2(47-2*d,46),GOLD,2,true)
	label(86,35,state.title,24,IVORY,true)
	var phase := "APPROACHING" if walking else "ENCOUNTER"
	var caption := "%s   %d / %d" % [phase,stage_index+1,stage_count] if stage_count else "P R A C T I C E"
	if banner:
		caption = "%s   ·   %s   %d / %d" % [banner,"APPROACHING" if walking else "FIGHT",stage_index+1,stage_count]
	label(87,57,caption,12,GOLD)
	var hint := "Click an enemy to focus"
	if state.focus_id >= 0:
		hint = "Focus  ·  " + state.units[state.focus_id].display_name + "   ×"
	var info_x := roundf(365+(head_width-1280)*.46)
	focus_bounds = Rect2(info_x-4,38 if progress_info else 14,270,36)
	if progress_info:
		var level: int = progress_info.level
		var goal: int = progress_info.goal
		var earned: int = progress_info.progress
		var points: int = progress_info.points
		var progress := "%d / %d XP" % [earned,goal] if goal else "MAX"
		if discoveries:
			var skill := discoveries[0]
			var color := discovery_tints[0]
			label(info_x+38,15,"NEW SKILL DISCOVERED",11,color)
			label(info_x+38,34,skill.title,16,IVORY,true)
		else:
			label(info_x,23,"Lv %d    %s    ·    %d pts" % [level,progress,points],14,GOLD)
			box(info_x,31,239,4,LINE)
			box(info_x,31,239 * (float(earned)/goal if goal else 1.0),4,MINT)
		var message := reward_text if reward_text else hint
		label(info_x,58,"Save failed" if save_error else message,14,ROSE if save_error else MINT)
		label(235,57,"ENEMY LV  %d" % enemy_level,12,PURPLE)
	elif banner:
		_fight_progress(head_width-595 if stage_count > 6 else head_width-568)
		if discoveries:
			label(info_x+38,15,"NEW SKILL DISCOVERED",11,discovery_tints[0])
			label(info_x+38,34,discoveries[0].title,16,IVORY,true)
		if not state.outcome:
			if discoveries:
				focus_bounds.position.y = 38
			label(info_x,58 if discoveries else 45,hint,15,MINT if state.focus_id >= 0 else MUTED)
	elif not state.outcome:
		label(info_x,45,hint,15,MINT if state.focus_id >= 0 else MUTED)
	var seconds := state.tick / BattleState.HZ
	var clock_x := head_width-(414 if banner else 661)
	if state.outcome:
		label(clock_x,46,"%.2f s" % (float(state.tick)/BattleState.HZ),16,IVORY)
	else:
		label(clock_x+7,46,"%02d:%02d" % [seconds/60,seconds%60],20,IVORY)
	if not $Performance.showing_log:
		return
	draw_set_transform($Performance.position,0,$Performance.scale)
	if not state.outcome:
		label(hud_width-326,19,"Scroll to review    ·    M for meter",14,MUTED,false,298,HORIZONTAL_ALIGNMENT_RIGHT)
	var last := history.size()-scroll
	var first := maxi(0,last-_rows())
	for i in range(first,last):
		var e := history[i]
		var y := (22 if state.outcome else 45) + (i-first)*22
		if i == last-1:
			box(25,y-18,hud_width-50,23,Color("19253a"))
		label(32,y,"%05.2f" % (e.tick/float(BattleState.HZ)),14,MUTED)
		var tint: Color = tints[e.actor_id] if e.actor_id >= 0 else MUTED
		var source: String = state.units[e.actor_id].display_name if e.actor_id >= 0 else "Prior fight"
		diamond(107,y-5,4,tint)
		label(123,y,source,15,tint,false,172)
		match e.kind:
			BattleEvent.HEAL:
				UnitStats.draw(self,"Health",300,y-15,18)
			BattleEvent.HIT:
				UnitStats.draw(self,"Armor" if e.armor_prevented else "Attack damage",300,y-15,18)
			BattleEvent.START when e.energy:
				UnitStats.draw(self,"Energy",300,y-15,18)
		label(323,y,_description(e),15,GOLD if e.bonus or e.kind == BattleEvent.END else IVORY,false,hud_width-348)
