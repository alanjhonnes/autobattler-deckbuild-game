extends "res://combat/view/ink.gd"

var compact := false
var grid := false
var focused := false
var selected := false
var pending_label := ""
var warning := ""
var warning_progress := 0.0
var unit: CombatantState
var tick := 0
var accent: Color
var anchor: Vector2
const FLOAT_TICKS := 49
const FLOAT_SIZE := 19
const ROW_HEIGHT := 27
const SkillIcon = preload("res://party/skill_icon.gd")
const INSTANT_TICKS := BattleState.HZ
var instant_skill: SkillDefinition
var instant_started := 0
var cast_icon := SkillIcon.new()
var instant_icon := SkillIcon.new()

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
var finished := false
var actor := preload("res://combat/view/pixel_actor.gd").new()


func bind(data: CombatantState, place: Vector2, tint: Color) -> void:
	unit = data
	anchor = place
	accent = tint
	actor.position = anchor
	actor.light_mask = 2
	actor.enemy = unit.hostile
	if grid:
		actor.scale = Vector2.ONE*.55
	elif compact:
		actor.scale = Vector2(0.95,0.95)
	actor.profile = unit.definition.appearance if unit.definition.appearance else ActorProfile.new()
	actor.weapon = unit.definition.equipment
	$Overlay.draw.connect(_overlay)
	for icon in [cast_icon, instant_icon]:
		icon.mouse_filter = MOUSE_FILTER_IGNORE
		icon.hide()
		$Overlay.add_child(icon)


func travel(progress: float) -> void:
	var offset := 0.0
	if unit.hostile:
		offset = (1.0-progress)*810.0
	else:
		offset = sin(progress*PI)*85.0
	actor.walking = progress < 1.0
	actor.stride = progress*TAU*9.0 + unit.id*1.8
	actor.position = anchor + Vector2(roundf(offset),0)
	align_overlay()
	actor.queue_redraw()


func _plate() -> Rect2:
	if grid:
		return Rect2(-66,-136,132,34)
	if unit.hostile and not compact:
		return Rect2(-88,-265,176,34)
	return Rect2(-77,-213,154,34)


func align_overlay() -> void:
	# The visible plate is also a target. Keep its hit area with the sprite.
	var frame: Transform2D = get_parent().get_global_transform().affine_inverse()*actor.get_parent().get_global_transform()
	var plate := _plate()
	position = frame*(actor.position+plate.position)
	size = plate.size*frame.get_scale()
	$Overlay.position = -plate.position*frame.get_scale()
	$Overlay.scale = frame.get_scale()


func is_unit_at(point: Vector2) -> bool:
	if unit.health <= 0:
		return false
	if get_global_rect().has_point(point):
		return true
	point = actor.get_parent().to_local(point)
	var foot := actor.position
	if grid:
		return Rect2(foot-Vector2(60,100),Vector2(120,106)).has_point(point)
	var height := 215 if unit.hostile and not compact else 163
	var motion: float = actor.lunge * actor.scale.x * (-1 if unit.hostile else 1)
	var width := 110 if height == 215 else 80
	return Rect2(foot + Vector2(motion-width,-height),Vector2(width*2,height+10)).has_point(point)


func react(event: BattleEvent) -> void:
	# Instants have already resolved by the time the view reads unit.action.
	if event.kind == BattleEvent.START and event.actor_id == unit.id:
		for slot in unit.loadout.slots:
			if slot.definition.id == event.skill_id and slot.definition.timing == SkillDefinition.Timing.INSTANT:
				instant_skill = slot.definition
				instant_started = event.tick
				break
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
		message = "Blocked" if not event.landed and event.blocked else "−%d" % event.amount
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
	if tick - instant_started >= INSTANT_TICKS or finished or unit.health <= 0:
		instant_skill = null
	var casting := unit.action != null and not finished and unit.health > 0
	_sync_icon(cast_icon, unit.action.skill if casting else null, 0)
	_sync_icon(instant_icon, instant_skill, 1)
	popup_tick = maxf(popup_tick,tick)
	_expire_popups()
	focused = unit.id == state.focus_id
	pending_label = ""
	if unit.pending:
		var pending_skill := unit.pending.slot.definition
		var target := pending_skill.targeting.order_detail(pending_skill.targets_ally)
		if not target:
			target = state.units[unit.pending.target_id].display_name
		pending_label = "Next · %s → %s" % [pending_skill.title,target]
	warning = ""
	for caster in state.units:
		if caster.hostile and caster.action and caster.action.skill.timing == SkillDefinition.Timing.CAST:
			if caster == unit or unit.id in caster.action.target_ids:
				var cast := caster.action
				warning = "%s  %.1fs" % [cast.skill.title,(cast.due-tick)/float(BattleState.HZ)]
				warning_progress = float(tick-cast.started)/maxi(1,cast.due-cast.started)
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


func _draw_plate() -> void:
	var plate := _plate()
	var x := plate.position.x+7
	var y := plate.position.y
	var width := plate.size.x-14
	var edge := MINT if focused else (GOLD if selected and not finished else LINE)
	var tint := GOLD if _prominent() else accent
	$Overlay.draw_rect(plate,Color("08111feb"))
	$Overlay.draw_rect(plate,edge,false,1)
	if selected and not finished:
		$Overlay.diamond(0,y-4,5,GOLD)
	var font := 12 if grid else 14
	var health := str(unit.health)
	var heart := width-ThemeDB.fallback_font.get_string_size(health,HORIZONTAL_ALIGNMENT_LEFT,-1,font).x-17
	$Overlay.label(x,y+15,unit.display_name,font,IVORY,false,heart-2)
	UnitStats.draw($Overlay,"Health",x+heart,y+2,16)
	$Overlay.label(x,y+15,health,font,tint,false,width,HORIZONTAL_ALIGNMENT_RIGHT)
	var bar := y+18
	$Overlay.box(x,bar,width,5,LINE)
	$Overlay.box(x,bar,width*unit.health_ratio(),5,tint)
	$Overlay.box(x,bar,width*unit.health_ratio(),1,tint.lightened(.4))
	var energy_width := width-unit.max_adrenaline*11-3
	UnitStats.draw($Overlay,"Energy",x-2,bar+3,13)
	$Overlay.box(x+12,bar+8,energy_width-12,3,LINE)
	$Overlay.box(x+12,bar+8,(energy_width-12)*clampf(unit.energy/maxi(1,unit.max_energy),0.,1.),3,BLUE)
	for i in unit.max_adrenaline:
		$Overlay.diamond(x+energy_width+10+i*11,bar+9,4,GOLD if unit.adrenaline > i else Color("46516a"))
	if pending_label and not finished:
		_ribbon(0,25,95,Color("11283bf5"))
		_caption(0,29,pending_label,12,MINT)


func _sync_icon(icon: SkillIcon, skill: SkillDefinition, row: int) -> void:
	icon.visible = skill != null
	if not skill:
		return
	var side := 18 if grid else 22
	var plate := _plate()
	icon.position = Vector2(plate.position.x+side*.5+row*8,plate.end.y+4+side*.5+row*(side+2))
	icon.scale = Vector2.ONE*side/40.0
	var visual := SkillVisual.for_skill(skill,unit.definition)
	if icon.visual != visual:
		icon.visual = visual
		icon.queue_redraw()


func _activation(icon: SkillIcon, title: String, progress: float, tint: Color, timer := "") -> void:
	var side := icon.scale.x*40
	var x := icon.position.x+side*.5+2
	var y := icon.position.y
	var width := _plate().end.x-x
	var h := side*.5-1
	var right := x+width
	var border := PackedVector2Array([
		Vector2(x+4,y-h),Vector2(right-4,y-h),Vector2(right,y-h+4),Vector2(right,y+h-4),
		Vector2(right-4,y+h),Vector2(x+4,y+h),Vector2(x,y+h-4),Vector2(x,y-h+4),Vector2(x+4,y-h)])
	$Overlay.draw_colored_polygon(border,Color("111421"))
	var fill := (width-6)*progress
	$Overlay.box(x+3,y-h+2,fill,2*h-4,tint.darkened(.53))
	$Overlay.box(x+3,y-h+2,fill,2,tint.darkened(.22))
	if fill >= 2:
		$Overlay.box(x+1+fill,y-h+2,2,2*h-4,tint.lightened(.4))
	$Overlay.draw_polyline(border,tint,1.5,true)
	var space := width-14
	var px := 11 if grid else 13
	if timer and ThemeDB.fallback_font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x+33 <= space:
		_caption(x+width-21,y+4,timer,11,IVORY,false,32)
		space -= 33
	while px > 9 and ThemeDB.fallback_font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x > space:
		px -= 1
	_caption(x+7+space*.5,y+4,title,px,IVORY,false,space)


func _overlay() -> void:
	var x := 0.
	var y := _plate().end.y
	var top := _plate().position.y-3
	if unit.health > 0:
		_draw_plate()
		if cast_icon.visible:
			var action := unit.action
			var ratio := clampf(float(tick-action.started)/maxi(1,action.due-action.started),0,1)
			var timer := "%.1fs" % ((action.due-tick)/float(BattleState.HZ))
			_activation(cast_icon,action.skill.title,ratio,ROSE if unit.hostile else GOLD,timer)
		else:
			var status := "Survived" if finished else ("Recovering" if unit.delays else "Ready")
			_caption(0,y+17,status,11 if grid else 12,MUTED)
		y += 26
		if instant_skill:
			_activation(instant_icon,instant_skill.title,1.0,MINT)
			y += 24
		if grid:
			if unit.in_category(StatusDefinition.Category.CURSE):
				$Overlay.diamond(66,top+16,5,Color("ca78ff"))
		else:
			top = _draw_status(top)
	if popups:
		if grid:
			_draw_popups(79,-68,-28)
		else:
			_draw_popups(x,y,top)


func _draw_status(top: float) -> float:
	var x := 0.
	var marked := _prominent() != null
	if marked or focused:
		var radius := 73 if marked and focused else 42
		_ribbon(x,top-10,radius,Color("0b1022dc"))
		if focused:
			_caption(x-(31 if marked else 0),top-5,"◎ FOCUS",13,MINT)
		if marked:
			_caption(x+(33 if focused else 0),top-5,"◆ " + _prominent().definition.title.to_upper(),13,GOLD)
		top -= 23
	for stance in unit.in_category(StatusDefinition.Category.STANCE):
		_ribbon(x,top-10,88,Color("0b1022d9"))
		_caption(x,top-5,"%s %.1fs" % [stance.definition.title, stance.remaining / float(BattleState.HZ)],12,stance.definition.tint)
		top -= 23
	var tags := _status_labels()
	if not tags.is_empty():
		var line := "  ".join(tags)
		var px := 12 if tags.size() > 2 else 13
		var half := ThemeDB.fallback_font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x*.5
		_ribbon(x,top-10,minf(88,half+12),Color("0b1022d9"))
		_caption(x,top-5,line,px,Color("b0dbff"))
		top -= 23
	if warning and not unit.hostile:
		_ribbon(x,top-13,76,Color("5b142bfa"))
		$Overlay.diamond(x-58,top-13,9,Color("fe986d"))
		$Overlay.label(x-65,top-8,"!",14,Color("480c21"),false,14,HORIZONTAL_ALIGNMENT_CENTER)
		_caption(x+9,top-8,warning,14,IVORY)
		$Overlay.box(x-68,top-3,136,2,Color("34162d"))
		$Overlay.box(x-68,top-3,136*warning_progress,2,Color("ff9667"))
		top -= 26
	return top-2


func _draw_popups(x: float, y: float, bottom: float) -> void:
	# Pack simultaneous effects side by side. Older rows move up as new hits arrive.
	var ceiling := (220 if finished else 80) - actor.position.y
	var below := y + 15
	var end := popups.size()
	while end > 0:
		var first := end - 1
		var newest := popups[first]
		var same := first
		while same > 0 and popups[same-1].born == newest.born and popups[same-1].text == newest.text and popups[same-1].color == newest.color:
			same -= 1
		var grouped := end-same > 3
		if grouped:
			first = same
		var width := newest.width
		while not grouped and first > 0 and popups[first-1].born == newest.born:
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
		if grouped:
			_caption(x,top+19,"%s × %d" % [newest.text,end-first],FLOAT_SIZE,Color(newest.color,fade),true)
			end = first
			continue
		var left := x-width*0.5
		for i in range(first,end):
			var popup := popups[i]
			_caption(left+popup.width*.5,top+19,popup.text,FLOAT_SIZE,Color(popup.color,fade),true,popup.width)
			left += popup.width+4
		end = first


func _prominent() -> StatusInstance:
	for status in unit.statuses:
		if status.definition.prominent: return status
	return null


func _status_labels() -> PackedStringArray:
	var groups := {}
	for status in unit.statuses:
		if status.definition.prominent or status.definition.category == StatusDefinition.Category.STANCE: continue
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
