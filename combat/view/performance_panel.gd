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
var showing_log := false


func meter_height() -> int:
	if not state or state.party_size <= 4:
		return 100
	return 100+19*(state.party_size-3)


func _right(index: int) -> float:
	return RIGHT[index]+(panel_width-1280)*(index+1)/HEADERS.size()
var toggle: Button


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	toggle = button(self,"Toggle","Battle log",Rect2(25,61,137,35),switch_mode)
	Inspect.hint(toggle,"Battle statistics","Switch between the meter and battle log (M).")


func bind(battle: BattleState, tints: Array[Color]) -> void:
	state = battle
	colors = tints
	metrics = Metrics.new(state.party_size)
	showing_log = false
	toggle.text = "Battle log"
	queue_redraw()


func summary() -> Dictionary:
	return {
		"outcome": state.outcome,
		"seconds": float(state.tick)/BattleState.HZ,
		"dps": Metrics.rate(metrics.team.damage,state.tick)
	}


func switch_mode() -> void:
	showing_log = not showing_log
	toggle.text = "DPS meter" if showing_log else "Battle log"
	mode_changed.emit()
	queue_redraw()


func _draw() -> void:
	if not state:
		return
	var final := not state.outcome.is_empty()
	draw_style_box(frame(PANEL,EDGE),Rect2(25,4,137,52))
	UnitStats.draw(self,"DPS",50,6,18)
	label(72,21,"TEAM DPS",13,MUTED)
	label(25,47,"%.1f" % Metrics.rate(metrics.team.damage,state.tick),24,GOLD,true,137,HORIZONTAL_ALIGNMENT_CENTER)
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
