extends "res://app/screen.gd"

signal mode_changed

const Inspect = preload("res://app/inspect.gd")
const Metrics = preload("res://combat/simulation/battle_metrics.gd")
const HEADERS := ["DPS", "Damage", "Share", "Taken", "Healing", "HPS", "Blocked", "Cleansed", "Interrupts"]
const RIGHT := [485, 585, 669, 759, 854, 930, 1030, 1134, 1243]
var metrics: Metrics
var state: BattleState
var colors: Array[Color]
var panel_width := 1280.
enum Tab { DPS, LOG, UNIT }
var current_tab := Tab.DPS
var showing_log: bool:
	get: return current_tab == Tab.LOG
var unit_tab: Button
var selected_card: Control
var first_row := 0
var max_scroll := 0
var dps_tab: Button
var log_tab: Button


func meter_height() -> int:
	if not state or state.party_size <= 4:
		return 100
	return 100+19*(state.party_size-3)


func _right(index: int) -> float:
	return RIGHT[index]+(panel_width-1280)*(index+1)/HEADERS.size()


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	dps_tab = button(self,"TeamDPS","",Rect2(25,4,137,29),select_tab.bind(Tab.DPS))
	# Draw the live value and DPS icon over the tab background.
	dps_tab.show_behind_parent = true
	dps_tab.accessibility_name = "Team DPS"
	log_tab = button(self,"BattleLog","Battle log",Rect2(25,36,137,29),select_tab.bind(Tab.LOG))
	unit_tab = button(self,"Unit","Unit",Rect2(25,68,137,29),select_tab.bind(Tab.UNIT))
	Inspect.hint(unit_tab,"Selected unit","Select a hero to see live stats, skills and effects.")
	Inspect.hint(dps_tab,"Team DPS","Show team and hero statistics (M).")
	Inspect.hint(log_tab,"Battle statistics","Switch between the meter and battle log (M).")
	_style_tabs()


func bind(battle: BattleState, tints: Array[Color]) -> void:
	state = battle
	colors = tints
	metrics = Metrics.new(state.party_size)
	select_tab(Tab.DPS)
	queue_redraw()


func summary() -> Dictionary:
	return {
		"outcome": state.outcome,
		"seconds": float(state.tick)/BattleState.HZ,
		"dps": Metrics.rate(metrics.team.damage,state.tick)
	}


func switch_mode() -> void:
	select_tab(Tab.DPS if showing_log else Tab.LOG)


func _style_tabs() -> void:
	style(dps_tab,false,current_tab == Tab.DPS)
	style(unit_tab,false,current_tab == Tab.UNIT)
	style(log_tab,false,showing_log)


func select_tab(tab: Tab) -> void:
	if current_tab == tab:
		return
	current_tab = tab
	_style_tabs()
	mode_changed.emit()
	queue_redraw()


func _draw() -> void:
	if not state:
		return
	var final := not state.outcome.is_empty()
	label(32,24,"Team DPS",14,IVORY)
	label(103,24,"%.1f" % Metrics.rate(metrics.team.damage,state.tick),14,GOLD,true,53,HORIZONTAL_ALIGNMENT_RIGHT)
	if current_tab == Tab.UNIT:
		_draw_unit()
		return
	if showing_log:
		return
	if not final:
		label(panel_width-357,17,"M   ·   Battle log       Space   ·   Pause",14,MUTED,false,330,HORIZONTAL_ALIGNMENT_RIGHT)
	var header := 16 if final else 35
	label(189,header,"Hero",14,MUTED)
	UnitStats.draw(self,"DPS",_right(0)-52,header-15,18)
	for i in HEADERS.size():
		label(_right(i)-94,header,HEADERS[i],14,MUTED,false,94,HORIZONTAL_ALIGNMENT_RIGHT)
	var spacing := mini(19,(meter_height()-40)/metrics.heroes.size())
	for i in metrics.heroes.size():
		var baseline := header + (i+1)*spacing
		if i%2 == 0:
			box(182,baseline-spacing+3,panel_width-207,spacing,PANEL)
		var title := state.units[i].display_name
		if state.party_size > 4:
			title = "%d  %s" % [i+1,title]
		_row(title,metrics.heroes[i],colors[i],baseline)
	if final:
		box(182,meter_height()-22,panel_width-207,1,LINE)
		_row("Team",metrics.team,GOLD,meter_height()-6)


func _row(title: String, totals: Metrics.Totals, tint: Color, y: int) -> void:
	var share := float(totals.damage)/metrics.team.damage if metrics.team.damage else 0.0
	diamond(194,y-5,4,tint)
	label(208,y,title,14,tint,false,108)
	box(322,y-10,101,8,LINE)
	box(322,y-10,101*share,8,tint)
	var values := [
		"%.1f" % Metrics.rate(totals.damage,state.tick), str(totals.damage),
		"%.0f%%" % (100*share), str(totals.taken), str(totals.healing),
		"%.1f" % Metrics.rate(totals.healing,state.tick), str(totals.blocked),
		str(totals.cleansed), str(totals.interrupts)
	]
	for i in values.size():
		var color := tint if i == 0 else IVORY
		if values[i] in ["0","0.0","0%"]:
			color = MUTED
		label(_right(i)-85,y,values[i],14,color,false,85,HORIZONTAL_ALIGNMENT_RIGHT)


func select_card(card: Control) -> void:
	selected_card = card
	first_row = 0
	queue_redraw()


func scroll_unit(direction: int) -> void:
	first_row = clampi(first_row+direction,0,max_scroll)
	queue_redraw()


func _draw_unit() -> void:
	if not selected_card:
		label(190,52,"Select a hero",16,MUTED)
		return
	var unit: CombatantState = selected_card.unit
	var skills_x := 540.
	var effects_x := panel_width-275
	var column := (effects_x-skills_x)/2
	var rows := floori((meter_height()-22)/19.)
	var slots := unit.loadout.slots
	var count := slots.size()+int(unit.loadout.passive != null)
	var effects: Array = selected_card.status_icons.filter(func(icon): return icon.visible)
	var skill_rows := ceili(count/2.)
	max_scroll = maxi(0,maxi(skill_rows,effects.size())-rows)
	first_row = mini(first_row,max_scroll)

	label(185,19,unit.display_name,17,GOLD,true,340)
	var stats := UnitStats.vitals(unit.stats)
	stats.Health = "%d / %d HP" % [unit.health,unit.max_health]
	stats.Energy = "%.1f / %d EN" % [unit.energy,unit.max_energy]
	stats.merge(UnitStats.attacks(unit.stats))
	var index := 0
	for key in stats:
		var x := 185 if index < 4 else 366
		var y := 39+19*(index%4)
		UnitStats.draw(self,key,x,y-14,16)
		label(x+21,y,stats[key],14,IVORY)
		index += 1
	diamond(374,91,5,GOLD)
	label(387,96,"%d / %d adrenaline" % [unit.adrenaline,unit.max_adrenaline],14,IVORY)

	box(skills_x-12,6,1,meter_height()-12,LINE)
	box(effects_x-12,6,1,meter_height()-12,LINE)
	if state.outcome:
		label(skills_x,18,"SKILLS   /   COOLDOWNS",13,MUTED)
	label(effects_x,18,"STATUS EFFECTS",13,MUTED)
	if max_scroll:
		label(effects_x+125,18,"Scroll  %d/%d" % [first_row+1,max_scroll+1],13,GOLD)
	var start := mini(first_row,maxi(0,skill_rows-rows))*2
	for i in range(start,mini(count,start+rows*2)):
		var x := skills_x+column*(i%2)
		var y := 39+19*floori((i-start)/2.)
		var slot := unit.loadout.get_slot(i)
		var title := slot.definition.title if slot else unit.loadout.passive.title
		var note := _cooldown(unit,slot) if slot else "Passive"
		label(x,y,title,14,IVORY,false,column-86)
		label(x+column-83,y,note,14,MINT if note == "Ready" else GOLD,false,60,HORIZONTAL_ALIGNMENT_RIGHT)
	if effects.is_empty():
		label(effects_x,39,"No active effects",14,MUTED)
	start = mini(first_row,maxi(0,effects.size()-rows))
	for i in range(start,mini(effects.size(),start+rows)):
		var badge = effects[i]
		var effect: StatusInstance = badge.active
		var y := 39+19*(i-start)
		var title := effect.definition.title
		if badge.stacks > 1:
			title += " ×%d" % badge.stacks
		diamond(effects_x+4,y-5,4,effect.definition.tint)
		label(effects_x+15,y,title,14,IVORY,false,170)
		var time := "%.1fs" % (ceilf(effect.remaining*10./BattleState.HZ)/10.) if effect.timed else "∞"
		label(effects_x+185,y,time,14,BLUE,false,65,HORIZONTAL_ALIGNMENT_RIGHT)


func _cooldown(unit: CombatantState, slot: SkillSlotState) -> String:
	if slot.remaining:
		var seconds := unit.stats.cooldown_seconds(slot.work_remaining)
		return "%.1fs" % (ceilf(seconds*10)/10.) if is_finite(seconds) else "Paused"
	if unit.action and unit.action.slot == slot:
		return "Active"
	if unit.pending and unit.pending.slot == slot:
		return "Queued"
	return "Ready"
