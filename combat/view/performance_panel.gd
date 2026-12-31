extends "res://app/screen.gd"

signal mode_changed

const Inspect = preload("res://app/inspect.gd")
const Metrics = preload("res://combat/simulation/battle_metrics.gd")
const TAB_SIZE := Vector2(148,32)
const TAB_GAP := 4.
const TAB_OVERLAP := 6.
const SIDE := 25.
const SKILLS_X := 410.
const EFFECTS_WIDTH := 300.
const HEADERS := ["DPS", "Damage", "Share", "Taken", "Healing", "HPS", "Blocked", "Cleansed", "Interrupts"]
const RIGHT := [397, 501, 604, 707, 811, 905, 1014, 1126, 1243]
var metrics: Metrics
var state: BattleState
var colors: Array[Color]
var skills := preload("res://combat/view/unit_skills_panel.gd").new()
var effects := preload("res://combat/view/unit_status_panel.gd").new()
var panel_width := 1280.:
	set(value):
		panel_width = value
		_layout_tabs()
		refresh_unit_icons()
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
	skills.name = "Skills"
	skills.hide()
	add_child(skills)
	effects.name = "Effects"
	effects.hide()
	add_child(effects)
	var bounds := Rect2(Vector2.ZERO,TAB_SIZE)
	dps_tab = button(self,"TeamDPS","",bounds,select_tab.bind(Tab.DPS))
	# Draw the live value over the tab background.
	dps_tab.show_behind_parent = true
	dps_tab.accessibility_name = "Team DPS"
	log_tab = button(self,"BattleLog","Battle log",bounds,select_tab.bind(Tab.LOG))
	unit_tab = button(self,"Unit","Unit",bounds,select_tab.bind(Tab.UNIT))
	_layout_tabs()
	Inspect.hint(unit_tab,"Selected unit","Select a hero to see live stats, skills and effects.")
	Inspect.hint(dps_tab,"Team DPS","Show team and hero statistics (M).")
	Inspect.hint(log_tab,"Battle statistics","Switch between the meter and battle log (M).")
	_style_tabs()


func _layout_tabs() -> void:
	if not unit_tab:
		return
	var middle := Vector2((panel_width-TAB_SIZE.x)/2,TAB_OVERLAP-TAB_SIZE.y)
	var step := Vector2(TAB_SIZE.x+TAB_GAP,0)
	dps_tab.position = middle-step
	log_tab.position = middle
	unit_tab.position = middle+step
	queue_redraw()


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
	refresh_unit_icons()
	_style_tabs()
	mode_changed.emit()
	queue_redraw()


func _draw() -> void:
	if not state:
		return
	var final := not state.outcome.is_empty()
	var tab := dps_tab.position
	label(tab.x+10,tab.y+22,"Team DPS",15,IVORY)
	label(tab.x+83,tab.y+22,"%.1f" % Metrics.rate(metrics.team.damage,state.tick),15,GOLD,true,55,HORIZONTAL_ALIGNMENT_RIGHT)
	if current_tab == Tab.UNIT:
		_draw_unit()
		return
	if showing_log:
		return
	if not final:
		label(panel_width-357,19,"M   ·   Battle log       Space   ·   Pause",14,MUTED,false,330,HORIZONTAL_ALIGNMENT_RIGHT)
	var header := 20 if final else 36
	label(SIDE+7,header,"Hero",14,MUTED)
	UnitStats.draw(self,"DPS",_right(0)-52,header-15,18)
	for i in HEADERS.size():
		label(_right(i)-94,header,HEADERS[i],14,MUTED,false,94,HORIZONTAL_ALIGNMENT_RIGHT)
	var spacing := mini(19,(meter_height()-(44 if final else 40))/metrics.heroes.size())
	for i in metrics.heroes.size():
		var baseline := header + (i+1)*spacing
		if i%2 == 0:
			box(SIDE,baseline-spacing+3,panel_width-2*SIDE,spacing,PANEL)
		var title := state.units[i].display_name
		if state.party_size > 4:
			title = "%d  %s" % [i+1,title]
		_row(title,metrics.heroes[i],colors[i],baseline)
	if final:
		box(SIDE,meter_height()-22,panel_width-2*SIDE,1,LINE)
		_row("Team",metrics.team,GOLD,meter_height()-6)


func _row(title: String, totals: Metrics.Totals, tint: Color, y: int) -> void:
	var share := float(totals.damage)/metrics.team.damage if metrics.team.damage else 0.0
	diamond(SIDE+12,y-5,4,tint)
	label(SIDE+26,y,title,14,tint,false,140)
	box(199,y-10,130,8,LINE)
	box(199,y-10,130*share,8,tint)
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
	refresh_unit_icons()
	queue_redraw()


func scroll_unit(direction: int) -> void:
	first_row = clampi(first_row+direction,0,max_scroll)
	refresh_unit_icons()
	queue_redraw()


func refresh_unit_icons() -> void:
	skills.visible = current_tab == Tab.UNIT and is_instance_valid(selected_card)
	effects.visible = skills.visible
	if skills.visible:
		skills.position = Vector2(SKILLS_X,18)
		skills.size = Vector2(panel_width-SIDE-EFFECTS_WIDTH-24-SKILLS_X,meter_height()-22)
		effects.position = Vector2(panel_width-SIDE-EFFECTS_WIDTH,6)
		effects.size = Vector2(EFFECTS_WIDTH,meter_height()-12)
		var badges: Array = selected_card.status_icons.filter(func(icon): return icon.visible)
		max_scroll = maxi(skills.overflow(selected_card.unit),effects.overflow_rows(badges.size()))
		first_row = mini(first_row,max_scroll)
		skills.refresh(selected_card.unit,first_row)
		effects.refresh(badges,first_row)


func _draw_unit() -> void:
	if not selected_card:
		label(SIDE,52,"Select a hero",16,MUTED)
		return
	var unit: CombatantState = selected_card.unit
	var second_column := SIDE+190
	label(SIDE,19,unit.display_name,17,GOLD,true,340)
	var stats := UnitStats.vitals(unit.stats)
	stats.Health = "%d / %d HP" % [unit.health,unit.max_health]
	stats.Energy = "%.1f / %d EN" % [unit.energy,unit.max_energy]
	stats.merge(UnitStats.attacks(unit.stats))
	var index := 0
	for key in stats:
		var x := SIDE if index < 4 else second_column
		var y := 39+19*(index%4)
		UnitStats.draw(self,key,x,y-14,16)
		label(x+21,y,stats[key],14,IVORY)
		index += 1
	diamond(second_column+8,91,5,GOLD)
	label(second_column+21,96,"%d / %d adrenaline" % [unit.adrenaline,unit.max_adrenaline],14,IVORY)

	box(skills.position.x-12,6,1,meter_height()-12,LINE)
	box(effects.position.x-12,6,1,meter_height()-12,LINE)
