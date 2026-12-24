extends "res://combat/view/ink.gd"

var compact := false
var focused := false
var warning := ""
var warning_progress := 0.0
var unit: CombatantState
var tick := 0
var accent: Color
var anchor: Vector2
const FLOAT_TICKS := 49
const FLOAT_SIZE := 19
const ROW_HEIGHT := 27

class FloatingEffect:
	var born: int
	var text: String
	var color: Color
	var width: float


var popups: Array[FloatingEffect] = []
var popup_tick := 0.0
var impact := -100
var attack := -100
var stagger := -100
var fallen_at := -100
var current_target := ""
var finished := false
var actor := preload("res://combat/view/pixel_actor.gd").new()


func bind(data: CombatantState, place: Vector2, tint: Color) -> void:
	unit = data
	anchor = place
	accent = tint
	actor.position = anchor
	actor.light_mask = 2
	actor.enemy = unit.hostile
	if compact:
		actor.scale = Vector2(0.95,0.95)
	actor.profile = unit.definition.appearance if unit.definition.appearance else ActorProfile.new()
	actor.weapon = unit.definition.equipment
	$Overlay.draw.connect(_overlay)


func travel(progress: float) -> void:
	var offset := 0.0
	if unit.hostile:
		offset = (1.0-progress)*810.0
	else:
		offset = sin(progress*PI)*85.0
	actor.walking = progress < 1.0
	actor.stride = progress*TAU*9.0 + unit.id*1.8
	actor.position = anchor + Vector2(roundf(offset),0)
	$Overlay.position = actor.position - anchor
	actor.queue_redraw()


func is_unit_at(point: Vector2) -> bool:
	if unit.health <= 0:
		return false
	if Rect2(position,Vector2(294,46 if compact else 145)).has_point(point):
		return true
	var foot := actor.position
	var height := 215 if unit.hostile and not compact else 163
	if Rect2(foot - Vector2(87,height+27),Vector2(174,37)).has_point(point):
		return true
	var motion: float = actor.lunge * actor.scale.x * (-1 if unit.hostile else 1)
	var width := 110 if height == 215 else 80
	return Rect2(foot + Vector2(motion-width,-height),Vector2(width*2,height+10)).has_point(point)


func react(event: BattleEvent) -> void:
	if event.kind == BattleEvent.DEFEAT and event.target_id == unit.id:
		fallen_at = event.tick
	if event.kind == BattleEvent.HIT and event.actor_id == unit.id:
		attack = event.tick
	if event.target_id != unit.id or event.kind not in [BattleEvent.INTERRUPT, BattleEvent.HIT, BattleEvent.STATUS, BattleEvent.HEAL, BattleEvent.PROTECT, BattleEvent.CLEANSE, BattleEvent.PERIODIC_DAMAGE]:
		return
	if event.kind in [BattleEvent.HIT, BattleEvent.INTERRUPT]:
		stagger = event.tick
	if event.kind != BattleEvent.PERIODIC_DAMAGE:
		impact = event.tick
	var message := event.detail
	var message_color := GOLD
	if event.kind == BattleEvent.HEAL:
		message = "+%d HP" % event.amount
		message_color = MINT
	elif event.kind == BattleEvent.PROTECT:
		message = event.status_title
		message_color = BLUE
	elif event.kind == BattleEvent.CLEANSE:
		message = "Purified"
		message_color = MINT
	elif event.kind == BattleEvent.PERIODIC_DAMAGE:
		message = "−%d %s" % [event.amount, event.status_title]
		message_color = PURPLE
	elif event.kind == BattleEvent.HIT:
		message = "−%d" % event.amount
		message_color = IVORY if event.bonus == 0 else GOLD
	elif event.kind == BattleEvent.INTERRUPT:
		message = "Interrupted"
		message_color = MINT

	var popup := FloatingEffect.new()
	popup.born = event.tick
	popup.text = message
	popup.color = message_color
	popup.width = maxf(46,ceilf(serif.get_string_size(message,HORIZONTAL_ALIGNMENT_LEFT,-1,FLOAT_SIZE).x)+16)
	popups.append(popup)


func _expire_popups() -> void:
	while popups and popup_tick - popups[0].born >= FLOAT_TICKS:
		popups.pop_front()


# Once the simulation stops, let the last hits finish fading over the recap.
func finish(delta: float) -> void:
	if popup_tick >= tick+FLOAT_TICKS:
		return
	popup_tick += delta * BattleState.HZ
	_expire_popups()
	_animate()
	$Overlay.queue_redraw()


func refresh(state: BattleState) -> void:
	tick = state.tick
	finished = not state.outcome.is_empty()
	popup_tick = maxf(popup_tick,tick)
	_expire_popups()
	focused = unit.id == state.focus_id
	warning = ""
	for caster in state.units:
		if caster.hostile and caster.action and caster.action.skill.timing == SkillDefinition.Timing.CAST:
			if caster == unit or unit.id in caster.action.target_ids:
				var cast := caster.action
				warning = "%s  %.1fs" % [cast.skill.title,(cast.due-tick)/float(BattleState.HZ)]
				warning_progress = float(tick-cast.started)/maxi(1,cast.due-cast.started)
	current_target = state.units[unit.action.target_id].display_name if unit.action else ""
	if unit.action:
		var selection := unit.action.skill.targeting.label(unit.action.skill.targets_ally)
		if selection: current_target = selection
	_animate()
	queue_redraw()
	$Overlay.queue_redraw()


func _animate() -> void:
	actor.clock = popup_tick / BattleState.HZ
	var melee := not (actor.weapon and actor.weapon.ranged) and not actor.profile.ranged
	var recovery := 1.0-smoothstep(0,15,popup_tick-attack)
	var windup := 0.0
	if unit.action and unit.action.skill.timing == SkillDefinition.Timing.WEAPON:
		windup = 1.0-smoothstep(0,14,unit.action.due-tick)
	var push := 1.0-smoothstep(0,11,popup_tick-stagger)
	actor.lunge = roundf((32*recovery-7*windup if melee else -6*recovery)-push*8)
	actor.swing = (1.04*recovery-.35*windup) if melee else 0.0
	actor.lean = (.084*recovery-.048*windup if melee else -.052*recovery)-.113*push
	actor.draw_bow = 0
	actor.alive = unit.health > 0
	actor.dissolve = clampf((popup_tick-fallen_at)/18,0,1)
	var flash := 1.0+.26*(1.0-smoothstep(0,7,popup_tick-impact))
	actor.modulate = Color(flash,flash,flash)
	actor.queue_redraw()


func _caption(x: float, baseline: float, text: String, px: int, tint: Color, fancy := false, width := 174.0) -> void:
	var font: Font = serif if fancy else ThemeDB.fallback_font
	var start := Vector2(roundf(x-width*.5),roundf(baseline))
	var ink := Color("060918",.94*tint.a)
	$Overlay.draw_string_outline(font,start,text,HORIZONTAL_ALIGNMENT_CENTER,width,px,4,ink)
	$Overlay.draw_string(font,start,text,HORIZONTAL_ALIGNMENT_CENTER,width,px,tint)


func _ribbon(x: float, y: float, radius: float, tint: Color) -> void:
	var origin := Vector2(x,y)
	var points := PackedVector2Array([
		origin+Vector2(-radius,0),origin+Vector2(-radius+7,-11),
		origin+Vector2(radius-7,-11),origin+Vector2(radius,0),
		origin+Vector2(radius-7,11),origin+Vector2(-radius+7,11)])
	$Overlay.draw_colored_polygon(points,tint)


func _health(x: float, y: float) -> void:
	var marked := _prominent() != null
	var radius := 79 if unit.hostile and not compact else 63
	var width := radius * 2.0 * unit.health_ratio()
	var edge := MINT if focused else accent
	_caption(x,y-7,unit.display_name,16,GOLD if marked else IVORY)
	$Overlay.box(x-radius-3,y-2,radius*2+6,10,Color("080d1a"))
	$Overlay.box(x-radius,y,radius*2,6,Color("313046"))
	$Overlay.box(x-radius,y,width,6,accent.darkened(.25))
	$Overlay.box(x-radius,y,width,4,accent)
	$Overlay.box(x-radius,y,width,1,accent.lightened(.55))
	for side in [-1,1]:
		var end: float = x + side*(radius+4)
		$Overlay.diamond(end,y+3,6,Color("080d1a"))
		$Overlay.diamond(end,y+3,4 if focused else 2.5,edge)


func _overlay() -> void:
	var x := anchor.x - position.x
	var y := anchor.y - position.y - (215 if unit.hostile and not compact else 163)
	var top := y-28
	if unit.health > 0:
		_health(x,y)
		var marked := _prominent() != null
		if marked or focused:
			var radius := 73 if marked and focused else 42
			_ribbon(x,top-10,radius,Color("0b1022dc"))
			if focused:
				_caption(x-(31 if marked else 0),top-5,"◎ FOCUS",13,MINT)
			if marked:
				_caption(x+(33 if focused else 0),top-5,"◆ " + _prominent().definition.title.to_upper(),13,GOLD)
			top -= 23
		var tags := _status_labels()
		if not tags.is_empty():
			var line := "  ".join(tags)
			var px := 12 if tags.size() > 2 else 13
			var half := ThemeDB.fallback_font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x*.5
			_ribbon(x,top-10,minf(88,half+12),Color("0b1022d9"))
			_caption(x,top-5,line,px,Color("b0dbff"))
			top -= 23
		if warning:
			_ribbon(x,top-13,76,Color("5b142bfa"))
			$Overlay.diamond(x-58,top-13,9,Color("fe986d"))
			$Overlay.label(x-65,top-8,"!",14,Color("480c21"),false,14,HORIZONTAL_ALIGNMENT_CENTER)
			_caption(x+9,top-8,warning,14,IVORY)
			$Overlay.box(x-68,top-3,136,2,Color("34162d"))
			$Overlay.box(x-68,top-3,136*warning_progress,2,Color("ff9667"))
			top -= 26
	if popups:
		_draw_popups(x,y,top-2)


func _draw_popups(x: float, y: float, bottom: float) -> void:
	# Pack simultaneous effects side by side. Older rows move up as new hits arrive.
	var ceiling := (220 if finished else 80) - position.y
	var below := y + 15
	var end := popups.size()
	while end > 0:
		var first := end - 1
		var newest := popups[first]
		var width := newest.width
		while first > 0 and popups[first-1].born == newest.born:
			var extra := popups[first-1].width + 4
			if width + extra > 180:
				break
			width += extra
			first -= 1
		var age := (popup_tick-newest.born)/FLOAT_TICKS
		var fade := 1.0 - smoothstep(0.72,1.0,age)
		var top := bottom-ROW_HEIGHT-age*12
		if bottom-ROW_HEIGHT < ceiling:
			# Keep overflow clear of the header, nameplate and cast telegraph.
			top = below
			below += ROW_HEIGHT
		else:
			top = maxf(top,ceiling)
			bottom = top
		var left := x-width*0.5
		for i in range(first,end):
			var popup := popups[i]
			_caption(left+popup.width*.5,top+19,popup.text,FLOAT_SIZE,Color(popup.color,fade),true,popup.width)
			left += popup.width+4
		end = first


func _draw() -> void:
	if unit == null:
		return
	if compact:
		_enemy_row()
		return
	var data := unit.definition
	box(0,0,294,145,Color("151f31"))
	draw_rect(Rect2(0,0,294,145),LINE,false,1)
	box(0,0,294,2,accent)
	diamond(22,25,7,accent)
	diamond(22,25,3,Color("151f31"))
	if data.secondary:
		label(30,30,data.title + " / " + data.secondary.title,14,IVORY,true)
	else:
		label(34,32,data.title,18,IVORY,true)
	label(171,31,"%d / %d HP" % [unit.health,data.max_health],13,accent,false,109,HORIZONTAL_ALIGNMENT_RIGHT)
	box(14,44,266,7,LINE)
	box(14,44,266.0*unit.health/data.max_health,7,accent)
	label(14,74,"Energy  %d/%d" % [floori(unit.energy),data.max_energy],14,BLUE)
	label(131,74,"Adrenaline",14,MUTED)
	for i in data.max_adrenaline:
		diamond(223+i*20,69,6,GOLD if unit.adrenaline > i else Color("404e67"))
	var status := "Survived" if finished else "Ready"
	var ratio := 0.0
	var tint := accent
	if unit.health <= 0:
		status = "Defeated"
	elif unit.action != null:
		var a := unit.action
		var seconds := (a.due-tick)/float(BattleState.HZ)
		status = "%s → %s · %.1fs" % [a.skill.title,current_target,seconds]
		ratio = float(tick-a.started)/maxi(1,a.due-a.started)
	elif not unit.delays.is_empty():
		var remaining := 0
		for delay in unit.delays:
			remaining = maxi(remaining,delay.remaining)
		status = "Aftercast   ·   %.1fs" % (remaining/float(BattleState.HZ))
		tint = GOLD
	label(14,101,status,13,tint)
	box(14,109,266,3,LINE)
	box(14,109,266*ratio,3,tint)
	var timers := PackedStringArray()
	var numbered := PackedStringArray()
	for i in data.priorities.size():
		var slot := unit.loadout.get_slot(i)
		var note := "✓"
		if slot.remaining:
			note = "%.1fs" % (slot.remaining/float(BattleState.HZ))
		elif unit.action and unit.action.slot == slot:
			note = "…"
		elif not unit.can_pay(slot.definition):
			note = "–"
		timers.append(slot.definition.title + " " + note)
		numbered.append(str(i+1) + " " + note)
	if unit.health > 0 and not finished:
		var line := "   ".join(timers)
		if ThemeDB.fallback_font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x > 266:
			line = "  ".join(numbered)
		label(14,134,line,13,MUTED,false,266)


func _enemy_row() -> void:
	var tint := MINT if focused else accent
	box(0,0,294,45,Color("192c39" if focused else "151f31"))
	draw_rect(Rect2(0,0,294,45),MINT if focused else LINE,false,1)
	label(9,17,unit.display_name,14,tint if unit.health else MUTED)
	label(174,17,"%d / %d HP" % [unit.health,unit.definition.max_health],13,IVORY,false,110,HORIZONTAL_ALIGNMENT_RIGHT)
	box(8,21,278,3,LINE)
	box(8,21,278*unit.health_ratio(),3,tint)
	var info := "Defeated" if not unit.health else ("Recovering" if unit.delays else "Ready")
	if unit.action:
		info = "%s → %s   %.1fs" % [unit.action.skill.title,current_target,(unit.action.due-tick)/float(BattleState.HZ)]
	elif finished and unit.health:
		info = "Survived"
	label(9,40,info,13,ROSE if warning else MUTED)
	if focused:
		label(219,40,"FOCUS",12,MINT)



func _prominent() -> StatusInstance:
	for status in unit.statuses:
		if status.definition.prominent: return status
	return null


func _status_labels() -> PackedStringArray:
	var groups := {}
	for status in unit.statuses:
		if status.definition.prominent: continue
		var id := status.definition.id
		if not groups.has(id):
			groups[id] = {"title": status.definition.title, "count": 0, "time": status.remaining, "timed": status.timed, "stacked": status.definition.stacking == StatusDefinition.Stacking.INDEPENDENT}
		groups[id].count += 1
	var labels := PackedStringArray()
	for group in groups.values():
		var text: String = group.title
		if group.stacked: text += " ×%d" % group.count
		elif group.timed: text += " %.1fs" % (group.time / float(BattleState.HZ))
		labels.append(text)
	return labels
