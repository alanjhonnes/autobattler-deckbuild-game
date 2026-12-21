extends "res://combat/view/ink.gd"

var compact := false
var focused := false
var warning := ""
var unit: CombatantState
var tick := 0
var accent: Color
var anchor: Vector2
const FLOAT_TICKS := 49
const FLOAT_SIZE := 17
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
var current_target := ""
var finished := false
@onready var actor = $Actor


func bind(data: CombatantState, place: Vector2, tint: Color) -> void:
	set_process(false)
	unit = data
	anchor = place
	accent = tint
	actor.position = anchor
	actor.enemy = unit.hostile
	if compact:
		actor.scale = Vector2(0.95,0.95)
	actor.kind = unit.definition.title
	actor.weapon = unit.definition.equipped_weapon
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
	return Rect2(position,Vector2(294,46 if compact else 145)).has_point(point) or Rect2(position+actor.position-Vector2(90,235),Vector2(180,250)).has_point(point)


func react(event: BattleEvent) -> void:
	if event.kind == &"hit" and event.actor_id == unit.id:
		attack = event.tick
	if event.target_id != unit.id or event.kind not in [&"interrupt", &"hit", &"status", &"heal", &"protect", &"cleanse", &"poison_tick"]:
		return
	impact = event.tick
	var message := event.detail
	var message_color := GOLD
	if event.kind == &"heal":
		message = "+%d HP" % event.amount
		message_color = MINT
	elif event.kind == &"protect":
		message = "Aegis"
		message_color = BLUE
	elif event.kind == &"cleanse":
		message = "Purified"
		message_color = MINT
	elif event.kind == &"poison_tick":
		message = "−%d Poison" % event.amount
		message_color = PURPLE
	elif event.kind == &"hit":
		message = "−%d" % event.amount
		message_color = IVORY if event.bonus == 0 else GOLD
	elif event.kind == &"interrupt":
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
func _process(delta: float) -> void:
	popup_tick += delta * BattleState.HZ
	_expire_popups()
	$Overlay.queue_redraw()
	if popups.is_empty():
		set_process(false)


func refresh(state: BattleState) -> void:
	tick = state.tick
	finished = not state.outcome.is_empty()
	popup_tick = maxf(popup_tick,tick)
	_expire_popups()
	set_process(finished and not popups.is_empty())
	focused = unit.id == state.focus_id
	warning = ""
	for caster in state.units:
		if caster.hostile and caster.action and caster.action.skill.timing == SkillDefinition.Timing.CAST:
			if caster == unit or unit.id in caster.action.target_ids:
				warning = "! %s  %.1fs" % [caster.action.skill.title,(caster.action.due-tick)/60.0]
	current_target = state.units[unit.action.target_id].display_name if unit.action else ""
	if unit.action and unit.action.skill.pattern == SkillDefinition.Pattern.REAR:
		current_target = "Rear"
	elif unit.action and unit.action.skill.pattern == SkillDefinition.Pattern.ALL:
		current_target = "All allies" if unit.action.skill.targets_ally else "All foes"
	actor.clock = tick / 60.0
	actor.lunge = 0 if finished else maxf(0, 1 - (tick - attack)/14.0)*36
	actor.alive = unit.health > 0
	actor.modulate = Color.WHITE * (1.45 if not finished and tick - impact < 7 else 1.0)
	actor.queue_redraw()
	queue_redraw()
	$Overlay.queue_redraw()


func _overlay() -> void:
	var x := anchor.x
	var y := anchor.y - (215 if unit.hostile and not compact else 163)
	if unit.health > 0:
		var marked := unit.statuses.has(&"Mark")
		$Overlay.box(x-87,y-27,174,37,Color("0b1022ed"))
		$Overlay.label(x-83,y-7,unit.display_name,15,GOLD if marked else IVORY,false,166,HORIZONTAL_ALIGNMENT_CENTER)
		$Overlay.box(x-81,y,162,5,LINE)
		$Overlay.box(x-81,y,162.0*unit.health/unit.definition.max_health,5,accent)
		if focused:
			$Overlay.draw_rect(Rect2(x-87,y-27,174,37),MINT,false,2)
		var flags := ("◎ FOCUS" if focused else "") + ("   ◆ MARK" if marked else "")
		if flags:
			$Overlay.box(x-87,y-51,174,23,Color("0b1022ed"))
			$Overlay.label(x-87,y-34,flags,14,GOLD if marked else MINT,false,174,HORIZONTAL_ALIGNMENT_CENTER)
		if unit.protection_ticks or unit.ailments or unit.guard:
			var tags := PackedStringArray()
			if unit.guard:
				tags.append("Guard")
			if unit.protection_ticks:
				tags.append("Aegis %.1fs" % (unit.protection_ticks/60.0))
			if unit.ailments:
				tags.append("Poison ×%d" % unit.ailments.size())
			$Overlay.box(x-87,y-51,174,24,Color("0b1022ed"))
			$Overlay.label(x-87,y-34,"  ".join(tags),12,BLUE,false,174,HORIZONTAL_ALIGNMENT_CENTER)
		if warning:
			$Overlay.box(x-87,y-76,174,24,Color("641e37"))
			$Overlay.label(x-87,y-59,warning,15,IVORY,false,174,HORIZONTAL_ALIGNMENT_CENTER)
	if popups:
		_draw_popups(x,y)


func _draw_popups(x: float, y: float) -> void:
	# Pack simultaneous effects side by side. Older rows move up as new hits arrive.
	var bottom := y - (79 if warning else 54)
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
		var top := minf(bottom-ROW_HEIGHT,y-(106 if warning else 81)-age*22)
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
			$Overlay.box(left,top,popup.width,24,Color(0.04,0.07,0.14,0.9*fade))
			$Overlay.label(left,top+18,popup.text,FLOAT_SIZE,Color(popup.color,fade),true,popup.width,HORIZONTAL_ALIGNMENT_CENTER)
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
		var seconds := (a.due-tick)/60.0
		status = "%s → %s · %.1fs" % [a.skill.title,current_target,seconds]
		ratio = float(tick-a.started)/maxi(1,a.due-a.started)
	elif not unit.delays.is_empty():
		var remaining := 0
		for delay in unit.delays:
			remaining = maxi(remaining,delay.remaining)
		status = "Aftercast   ·   %.1fs" % (remaining/60.0)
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
			note = "%.1fs" % (slot.remaining/60.0)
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
		info = "%s → %s   %.1fs" % [unit.action.skill.title,current_target,(unit.action.due-tick)/60.0]
	elif finished and unit.health:
		info = "Survived"
	label(9,40,info,13,ROSE if warning else MUTED)
	if focused:
		label(219,40,"FOCUS",12,MINT)
