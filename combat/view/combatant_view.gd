extends "res://combat/view/ink.gd"

var compact := false
var grid := false
var focused := false
var focus_time := 0.0
var hp_edge := 0.0
var hp_last := 0.0
var damage_tick := -100
var cast_rect := Rect2()
var cast_activation_id := -1
var cast_fill := 0.
var broken_bar := Rect2()
var break_tick := -100

func confirm_focus() -> void:
	focus_time = .22
	set_process(true)
	$Overlay.queue_redraw()

func _process(delta: float) -> void:
	focus_time = maxf(0.,focus_time-delta) if focused else 0.
	set_process(focus_time > 0.)
	$Overlay.queue_redraw()

func _trail_ratio() -> float:
	return lerpf(hp_edge,hp_last,smoothstep(0.,.4,(popup_tick-damage_tick)/BattleState.HZ))

func _remember_health() -> void:
	var ratio := unit.health_ratio()
	if ratio <= 0. or ratio > hp_last:
		hp_edge = ratio
	elif ratio < hp_last:
		hp_edge = _trail_ratio()
		damage_tick = tick
	hp_last = ratio

func _draw_feedback() -> void:
	if focused and focus_time > 0.:
		var p := focus_time/.22
		var box_rect := _plate().grow(3.+roundf(15.*p*p))
		for corner in [Vector2(-1,-1),Vector2(1,-1),Vector2(-1,1),Vector2.ONE]:
			var at: Vector2 = box_rect.get_center()+corner*box_rect.size*.5
			var ink := Color(MINT,minf(1.,p*4.))
			$Overlay.draw_line(at,at-Vector2(corner.x*10,0),ink,2)
			$Overlay.draw_line(at,at-Vector2(0,corner.y*7),ink,2)
	var age := (popup_tick-break_tick)/(.38*BattleState.HZ)
	if age < 0. or age >= 1. or not broken_bar.has_area():
		return
	for i in 10:
		var u := (i+.5)/10.
		var point := broken_bar.position+broken_bar.size*Vector2(u,.5)
		point += Vector2((u-.5)*38*age,(i%3-1)*29*age+25*age*age)
		var half := Vector2(broken_bar.size.x*.045,0).rotated((i%5-2)*age)
		$Overlay.draw_line(point-half,point+half,Color(MINT,1.-age),4*(1.-age)+1)

var selected := false
var buff_tint := Color.TRANSPARENT
var ailment_tint := Color.TRANSPARENT
var _status_revision := -1
var _living := false
var _widths := {}
var _free_icons: Array[SkillIcon] = []
var _free_popups: Array[FloatingEffect] = []
var _periodic := {}
var warning := false
var warning_progress := 0.0
var unit: CombatantState
var tick := 0
var anchor: Vector2
const FLOAT_TICKS := 49
const FLOAT_SIZE := 19
const ROW_HEIGHT := 27
const POPUP_ICON := 20
const ICON_SPACE := POPUP_ICON + 3
const SkillIcon = preload("res://party/skill_icon.gd")
const StatusIcon = preload("res://combat/view/status_icon.gd")
var status_icons: Array[StatusIcon] = []
var skill_styles: Array[Dictionary] = []
var status_height := 0.0
const INSTANT_TICKS := 5 * BattleState.HZ
var instant_skill: SkillDefinition
var instant_started := 0
var cast_icon := SkillIcon.new()
var instant_icon := SkillIcon.new()

class FloatingEffect:
	var born: int
	var text: String
	var color: Color
	var width: float
	var icon: SkillIcon
	var source: StringName

	func matches(other: FloatingEffect) -> bool:
		if born != other.born or text != other.text or color != other.color or source != other.source:
			return false
		if not icon or not other.icon:
			return icon == other.icon
		return icon.visual.icon == other.icon.visual.icon and icon.visual.tint == other.icon.visual.tint


var popups: Array[FloatingEffect] = []
var show_numbers := true
var show_flash := true
var popup_tick := 0.0
var impact := -100
var attack := -100
var stagger := -100
var fallen_at := -100
var finished := false
var actor := preload("res://combat/view/pixel_actor.gd").new()


func bind(data: CombatantState, place: Vector2) -> void:
	unit = data
	hp_last = unit.health_ratio()
	hp_edge = hp_last
	set_process(false)
	anchor = place
	actor.position = anchor
	actor.light_mask = 2
	actor.enemy = unit.hostile
	if compact and not grid:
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
		return Rect2(-49,-146,98,12)
	return Rect2(-58,-244 if unit.hostile and not compact else -190,116,14)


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
		# Leave the boundary between rows to the next unit's clickable bar.
		return Rect2(foot-Vector2(76,132),Vector2(152,125)).has_point(point)
	var height := 215 if unit.hostile and not compact else 163
	var motion: float = actor.lunge * actor.scale.x * (-1 if unit.hostile else 1)
	var width := 110 if height == 215 else 80
	return Rect2(foot + Vector2(motion-width,-height),Vector2(width*2,height+10)).has_point(point)


func react(event: BattleEvent) -> void:
	if not event.applied: return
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
	if event.target_id == unit.id and event.kind in [BattleEvent.STATUS, BattleEvent.PROTECT]:
		impact = event.tick
		return
	if event.target_id != unit.id or event.kind not in [BattleEvent.INTERRUPT, BattleEvent.HIT, BattleEvent.HEAL, BattleEvent.CLEANSE, BattleEvent.PERIODIC_DAMAGE, BattleEvent.INDIRECT_DAMAGE]:
		return
	if not event.missed and event.kind in [BattleEvent.HIT, BattleEvent.INTERRUPT]:
		stagger = event.tick
	if not event.missed and event.kind != BattleEvent.PERIODIC_DAMAGE:
		impact = event.tick
	var message := ""
	var message_color := GOLD
	if event.kind == BattleEvent.HEAL:
		message = "+%d" % event.amount
		message_color = MINT
	elif event.kind == BattleEvent.CLEANSE:
		message = "✦"
		message_color = MINT
	elif event.kind in [BattleEvent.PERIODIC_DAMAGE, BattleEvent.INDIRECT_DAMAGE]:
		message = "−%d" % event.amount
		message_color = PURPLE
	elif event.missed:
		message = "Miss"
		message_color = MUTED
	elif event.kind == BattleEvent.HIT:
		message = "◇" if not event.landed and event.blocked else "−%d" % event.amount
		message_color = IVORY if event.bonus == 0 else GOLD
	elif event.kind == BattleEvent.INTERRUPT:
		if cast_activation_id == event.interrupted_id and cast_rect.has_area():
			broken_bar = cast_rect
			broken_bar.size.x *= maxf(.15,cast_fill)
			break_tick = event.tick
			cast_rect = Rect2()
		message = "×"
		message_color = MINT

	var popup: FloatingEffect = FloatingEffect.new() if _free_popups.is_empty() else _free_popups.pop_back()
	popup.born = event.tick
	popup.text = message
	popup.color = message_color
	popup.source = event.status_id if event.kind in [BattleEvent.PERIODIC_DAMAGE,BattleEvent.INDIRECT_DAMAGE] and event.status_id else event.skill_id
	popup.width = _popup_width(message)
	var visual := _damage_visual(event)
	if visual:
		popup.icon = SkillIcon.new() if _free_icons.is_empty() else _free_icons.pop_back()
		popup.icon.visual = visual
		popup.icon.mouse_filter = MOUSE_FILTER_IGNORE
		popup.icon.scale = Vector2.ONE*POPUP_ICON/40.
		popup.icon.hide()
		if not popup.icon.get_parent(): $Overlay.add_child(popup.icon)
		popup.icon.queue_redraw()
		popup.width += ICON_SPACE
	popups.append(popup)


func _damage_visual(event: BattleEvent) -> SkillVisual:
	if event.kind not in [BattleEvent.HIT, BattleEvent.PERIODIC_DAMAGE, BattleEvent.INDIRECT_DAMAGE]:
		return null
	var styles: Dictionary = skill_styles[event.actor_id] if event.actor_id >= 0 and event.actor_id < skill_styles.size() else {}
	if event.kind == BattleEvent.HIT:
		return styles.get(event.skill_id)
	if not event.status_icon:
		var source: SkillVisual = styles.get(event.source_skill_id,styles.get(event.status_id))
		if source:
			return source
	if _periodic.has(event.status_id): return _periodic[event.status_id]
	var visual := SkillVisual.new()
	_periodic[event.status_id] = visual
	visual.icon = event.status_icon if event.status_icon else &"seal"
	visual.tint = event.status_tint if event.status_icon or event.status_id else PURPLE
	return visual


func _popup_width(text: String) -> float:
	return ceilf(serif.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,FLOAT_SIZE).x)+6


func _expire_popups() -> void:
	while popups and popup_tick - popups[0].born >= FLOAT_TICKS:
		var popup: FloatingEffect = popups.pop_front()
		if popup.icon:
			popup.icon.hide()
			_free_icons.append(popup.icon)
			popup.icon = null
		_free_popups.append(popup)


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
	_sync_icon(instant_icon, instant_skill, 1 if casting else 0)
	if instant_skill:
		var age := float(tick-instant_started)/BattleState.HZ
		var flash := 1.0-smoothstep(0.0,.20,age)
		var remaining := float(INSTANT_TICKS-(tick-instant_started))/BattleState.HZ
		var fade := 1.0-smoothstep(0.0,.28,remaining)
		instant_icon.modulate = Color.WHITE*(1.0+flash*.65)
		instant_icon.modulate.a = 1.0-fade
		instant_icon.position.x += roundf(-8*flash+9*fade)
	popup_tick = maxf(popup_tick,tick)
	_remember_health()
	if not casting:
		cast_rect = Rect2()
	_expire_popups()
	focused = unit.id == state.focus_id
	_sync_status_icons()
	_animate()
	queue_redraw()
	$Overlay.queue_redraw()


func warn(progress: float) -> void:
	warning = true
	warning_progress = progress


func _animate() -> void:
	actor.clock = popup_tick / BattleState.HZ
	var recovery := 1.0-smoothstep(0,15,popup_tick-attack)
	var windup := 0.0
	if unit.action and unit.action.skill.timing == SkillDefinition.Timing.WEAPON:
		windup = 1.0-smoothstep(0,14,unit.action.due-tick)
	var push := 1.0-smoothstep(0,11,popup_tick-stagger)
	actor.combat_pose(recovery,windup,push)
	actor.alive = unit.health > 0
	actor.dissolve = clampf((popup_tick-fallen_at)/18,0,1)
	var flash := 1.0+.26*(1.0-smoothstep(0,7,popup_tick-impact))
	actor.modulate = Color(flash,flash,flash) if show_flash else Color.WHITE
	actor.queue_redraw()


func _caption(x: float, baseline: float, text: String, px: int, tint: Color, fancy := false, width := 174.0) -> void:
	var font: Font = serif if fancy else ThemeDB.fallback_font
	var start := Vector2(roundf(x-width*.5),roundf(baseline))
	var ink := Color("060918",.94*tint.a)
	$Overlay.draw_string_outline(font,start,text,HORIZONTAL_ALIGNMENT_CENTER,width,px,4,ink)
	$Overlay.draw_string(font,start,text,HORIZONTAL_ALIGNMENT_CENTER,width,px,tint)


func _draw_plate() -> void:
	var plate := _plate()
	var x := plate.position.x+2
	var y := plate.position.y+2
	var width := plate.size.x-4
	var edge := MINT if focused else (GOLD if selected and not finished else LINE)
	var tint := GOLD if _prominent() else (ROSE if unit.hostile else MINT)
	$Overlay.draw_rect(plate,Color("08111f"))
	$Overlay.draw_rect(plate,edge,false,1)
	var hp := width*unit.health_ratio()
	$Overlay.box(x,y,width,plate.size.y-8,LINE)
	if popup_tick-damage_tick < .4*BattleState.HZ:
		$Overlay.box(x,y,width*_trail_ratio(),plate.size.y-8,IVORY)
	$Overlay.box(x,y,hp,plate.size.y-8,tint)
	$Overlay.box(x,y,hp,1,tint.lightened(.42))
	var bar := plate.end.y-5
	var energy_width := width-unit.max_adrenaline*7
	$Overlay.box(x,bar,energy_width,3,LINE)
	$Overlay.box(x,bar,energy_width*clampf(unit.energy/maxi(1,unit.max_energy),0.,1.),3,BLUE)
	for i in unit.max_adrenaline:
		$Overlay.diamond(x+energy_width+5+i*7,bar+1.5,3,GOLD if unit.adrenaline > i else Color("46516a"))
	var mid := plate.get_center().y
	if focused or (selected and not finished):
		$Overlay.diamond(x-9,mid,7,Color("08111f"))
		$Overlay.diamond(x-9,mid,5,edge)
		if focused:
			$Overlay.diamond(x-9,mid,2,Color("08111f"))
	if warning:
		var point := Vector2(plate.end.x+9,mid)
		$Overlay.draw_circle(point,8,Color("39172a"))
		$Overlay.draw_arc(point,7,-PI*.5,TAU*warning_progress-PI*.5,24,ROSE,2)
		$Overlay.box(point.x-1,mid-4,2,5,GOLD)
		$Overlay.box(point.x-1,mid+2,2,2,GOLD)
	if unit.pending and not finished:
		$Overlay.diamond(plate.end.x+9,mid+16,5,MINT)


func _activation_width(title: String, side: float) -> float:
	if not _widths.has(title): _widths[title] = ThemeDB.fallback_font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,11).x
	var text_width: float = _widths[title]
	return clampf(ceilf(text_width)+side+10,_plate().size.x,150.)


func _sync_icon(icon: SkillIcon, skill: SkillDefinition, row: int) -> void:
	icon.visible = skill != null
	if not skill:
		return
	var side := 16 if grid else 18
	var plate := _plate()
	var span := _activation_width(skill.title,side)
	icon.position = Vector2(roundf((side-span)*.5),plate.end.y+1+side*.5+row*(side+1))
	if grid and row == 1:
		# Use the lower edge of the sprite for a simultaneous instant skill.
		icon.position.y = -24
	icon.scale = Vector2.ONE*side/40.0
	var visual := SkillVisual.for_skill(skill,unit.definition)
	if icon.visual != visual:
		icon.visual = visual
		icon.queue_redraw()


func _activation(icon: SkillIcon, title: String, progress: float, tint: Color) -> void:
	var side := icon.scale.x*40
	var x := icon.position.x+side*.5+2
	var y := icon.position.y
	var width := _activation_width(title,side)-side-2
	var h := side*.5-1
	var rect := Rect2(x,y-h,width,2*h)
	if icon == cast_icon:
		cast_rect = rect
		cast_activation_id = unit.action.activation_id if unit.action else -1
		cast_fill = progress
	var opacity := icon.modulate.a
	tint.a = opacity
	$Overlay.draw_rect(rect,Color("111421",opacity))
	var fill := (width-4)*progress
	$Overlay.box(x+2,y-h+2,fill,2*h-4,tint.darkened(.53))
	$Overlay.draw_rect(rect,tint,false,1)
	if icon == instant_icon:
		_instant_effect(rect)
	var space := width-4
	var px := 11 if grid else 12
	while px > 9 and ThemeDB.fallback_font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x > space:
		px -= 1
	_caption(x+2+space*.5,y+4,title,px,Color(IVORY,opacity),false,space)


func _instant_effect(rect: Rect2) -> void:
	var age := float(tick-instant_started)/BattleState.HZ
	var sweep := smoothstep(0.0,.25,age)
	var fade := 1.0-instant_icon.modulate.a
	var center := rect.get_center()
	if sweep < 1.0:
		$Overlay.draw_rect(rect,Color(MINT,.52*(1.0-sweep)))
		var x := rect.position.x+rect.size.x*sweep
		$Overlay.box(x-5,rect.position.y,10,rect.size.y,Color(MINT,.35*(1.0-sweep)))
		$Overlay.box(x-1,rect.position.y,2,rect.size.y,Color(IVORY,1.0-sweep))
		for edge in [rect.position.y,rect.end.y]:
			$Overlay.diamond(x,edge,4*(1.0-sweep),IVORY)
	if fade > 0.0:
		# A last glint splits outward as the row dissolves.
		var strength := sin(fade*PI)
		for direction in [-1,1]:
			var x: float = center.x+direction*(rect.size.x*.5+6)*fade
			$Overlay.box(x-12,center.y-1,24,2,Color(MINT,.7*strength))
			$Overlay.diamond(x,center.y,3*strength,Color(IVORY,strength))


func _overlay() -> void:
	var y := _plate().end.y
	var top := _plate().position.y-3
	if unit.health > 0:
		_draw_plate()
		if cast_icon.visible:
			var action := unit.action
			var ratio := clampf(float(tick-action.started)/maxi(1,action.due-action.started),0,1)
			_activation(cast_icon,action.skill.title,ratio,ROSE if unit.hostile else GOLD)
			y += 19
		if instant_skill:
			_activation(instant_icon,instant_skill.title,1.0,MINT)
			y += 19
		_draw_feedback()
		top -= status_height
	if not show_numbers:
		for popup in popups:
			if popup.icon:
				popup.icon.hide()
	if show_numbers and popups:
		if grid:
			_draw_popups(44,-68,-28)
		else:
			_draw_popups(0,y,top)


func _draw_amount(popup: FloatingEffect, text: String, left: float, top: float, width: float, fade: float) -> void:
	if popup.icon:
		popup.icon.position = Vector2(roundf(left+POPUP_ICON*.5),roundf(top+12))
		popup.icon.modulate.a = fade
		popup.icon.show()
		left += ICON_SPACE
		width -= ICON_SPACE
	_caption(left+width*.5,top+19,text,FLOAT_SIZE,Color(popup.color,fade),true,width)


func _draw_popups(x: float, y: float, bottom: float) -> void:
	# Pack simultaneous effects side by side. Older rows move up as new hits arrive.
	var ceiling := (220 if finished else 80) - actor.position.y
	var below := y + 15
	var end := popups.size()
	while end > 0:
		var first := end - 1
		var newest := popups[first]
		var same := first
		while same > 0 and popups[same-1].matches(newest):
			same -= 1
		var grouped := end-same > 3
		if grouped:
			first = same
			for i in range(first,end-1):
				if popups[i].icon:
					popups[i].icon.hide()
		var width := newest.width
		while not grouped and first > 0 and popups[first-1].born == newest.born:
			var extra := popups[first-1].width + 4
			if width + extra > (108 if grid else 180):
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
			var text := "%s × %d" % [newest.text,end-first]
			width = _popup_width(text) + (ICON_SPACE if newest.icon else 0)
			_draw_amount(newest,text,x-width*.5,top,width,fade)
			end = first
			continue
		var left := x-width*0.5
		for i in range(first,end):
			var popup := popups[i]
			_draw_amount(popup,popup.text,left,top,popup.width,fade)
			left += popup.width+4
		end = first


func _prominent() -> StatusInstance:
	for status in unit.statuses:
		if status.definition.prominent: return status
	return null


func _sync_status_icons() -> void:
	if _status_revision == unit.stats.revision and _living == (unit.health > 0):
		for badge in status_icons:
			if badge.visible: badge.update_timer()
		return
	_status_revision = unit.stats.revision
	_living = unit.health > 0
	buff_tint = Color.TRANSPARENT
	ailment_tint = Color.TRANSPARENT
	var priority := 2147483647
	var groups: Dictionary[StringName, StatusInstance] = {}
	var counts: Dictionary[StringName, int] = {}
	var totals: Dictionary[StringName, int] = {}
	if unit.health > 0:
		for status in unit.statuses:
			var id := status.definition.id
			if status.definition.category == StatusDefinition.Category.BUFF and status.definition.priority < priority:
				priority = status.definition.priority
				buff_tint = status.definition.tint
			if status.definition.category == StatusDefinition.Category.AILMENT and not ailment_tint.a:
				ailment_tint = status.definition.tint
			counts[id] = counts.get(id,0) + 1
			totals[id] = totals.get(id,0) + status.potency
			# Track the next expiry even when a later stack has a shorter duration.
			var current: StatusInstance = groups.get(id)
			if not current or (status.timed and (not current.timed or status.remaining < current.remaining)):
				groups[id] = status

	var pitch := 20 if grid else 24
	var columns := 5
	status_height = 0
	var index := 0
	for id in groups:
		if index == status_icons.size():
			var icon := StatusIcon.new()
			icon.mouse_filter = MOUSE_FILTER_IGNORE
			$Overlay.add_child(icon)
			status_icons.append(icon)
		var badge := status_icons[index]
		var column := index % columns
		if column == 0:
			status_height += pitch
		var row_size := mini(columns,groups.size()-index+column)
		badge.scale = Vector2.ONE * ((pitch-4)/44.0)
		if grid:
			badge.position = Vector2(82-floori(float(index)/columns)*pitch,-105+column*pitch)
		else:
			badge.position = Vector2((column-(row_size-1)*.5)*pitch,_plate().position.y-8-status_height+pitch*.5)
		badge.sync(groups[id],counts[id],totals[id],skill_styles)
		index += 1
	for unused in range(index,status_icons.size()):
		status_icons[unused].hide()
