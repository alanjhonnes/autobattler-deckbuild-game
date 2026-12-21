extends "res://app/screen.gd"

signal mode_changed

const Inspect = preload("res://app/inspect.gd")
const Metrics = preload("res://combat/simulation/battle_metrics.gd")
const HEADERS := ["DPS", "Damage", "Share", "Taken", "Healing", "HPS", "Blocked", "Cleansed", "Interrupts"]
const RIGHT := [485, 585, 669, 759, 854, 930, 1030, 1134, 1243]
var metrics: Metrics
var state: BattleState
var colors: Array[Color]
var showing_log := false
var toggle: Button


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	toggle = button(self,"Toggle","Battle log",Rect2(25,752,137,37),switch_mode)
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
	var top := 634 if final else 696
	draw_style_box(frame(PANEL,EDGE),Rect2(25,top,137,746-top))
	label(25,top+18,"TEAM DPS",13,MUTED,false,137,HORIZONTAL_ALIGNMENT_CENTER)
	label(25,top+(55 if final else 41),"%.1f" % Metrics.rate(metrics.team.damage,state.tick),30 if final else 24,GOLD,true,137,HORIZONTAL_ALIGNMENT_CENTER)
	if final:
		label(25,top+82,"%.2f s" % (float(state.tick)/BattleState.HZ),16,IVORY,false,137,HORIZONTAL_ALIGNMENT_CENTER)
	if showing_log:
		return
	if not final:
		label(923,707,"M   ·   Battle log       Space   ·   Pause",14,MUTED,false,330,HORIZONTAL_ALIGNMENT_RIGHT)
	var header := 655 if final else 727
	label(189,header,"Hero",14,MUTED)
	for i in HEADERS.size():
		label(RIGHT[i]-94,header,HEADERS[i],14,MUTED,false,94,HORIZONTAL_ALIGNMENT_RIGHT)
	for i in metrics.heroes.size():
		var baseline := header + (i+1)*(27 if final else 21)
		if i%2 == 0:
			box(182,baseline-16,1073,20,PANEL)
		_row(state.units[i].display_name,metrics.heroes[i],colors[i],baseline)
	if final:
		box(182,748,1073,1,LINE)
		_row("Team",metrics.team,GOLD,775)


func _row(title: String, totals: Metrics.Totals, tint: Color, y: int) -> void:
	var share := float(totals.damage)/metrics.team.damage if metrics.team.damage else 0.0
	diamond(194,y-5,4,tint)
	label(208,y,title,14,tint)
	box(300,y-10,123,8,LINE)
	box(300,y-10,123*share,8,tint)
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
		label(RIGHT[i]-85,y,values[i],14,color,false,85,HORIZONTAL_ALIGNMENT_RIGHT)
