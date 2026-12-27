extends "res://app/screen.gd"

signal closed(watch: bool)
signal finished(result: Dictionary)

const Setup = preload("res://app/dev/sandbox_setup.gd")
const Metrics = preload("res://combat/simulation/battle_metrics.gd")
const LIMIT := 120 * BattleState.HZ
const BUDGET_USEC := 8000

var simulation: BattleSimulation
var metrics: Metrics
var previous: Dictionary
var configuration: Dictionary
var status: Label
var progress := ProgressBar.new()
var watch: Button
var party := ""
var enemies := ""


func run(setup: Setup, last: Dictionary) -> void:
	size = Vector2(1280,800)
	previous = last
	configuration = setup.serialize()
	simulation = BattleSimulation.new(setup.snapshot(),PriorityAI.new())
	setup.apply(simulation.state)
	metrics = Metrics.new(simulation.state.party_size)
	party = _lineup(simulation.state.units.slice(0,simulation.state.party_size))
	enemies = _lineup(simulation.state.units.slice(simulation.state.party_size))
	button(self,"Back","‹  Setup",Rect2(48,40,116,42),closed.emit.bind(false))
	caption(self,"Quick test",Rect2(190,33,300,55),GOLD,32,true)
	caption(self,"Automatic orders   ·   120 s limit",Rect2(723,40,282,42),MUTED,16)
	watch = button(self,"Watch","Watch battle   ›",Rect2(1010,40,222,42),closed.emit.bind(true),true)
	watch.tooltip_text = "Start a live battle from the same setup."
	status = caption(self,"Simulating…",Rect2(48,340,1184,48),IVORY,22)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	progress.position = Vector2(320,410)
	progress.size = Vector2(640,10)
	progress.show_percentage = false
	progress.max_value = LIMIT
	add_child(progress)


func _lineup(units: Array) -> String:
	var counts := {}
	for unit in units:
		var title: String = unit.definition.title
		counts[title] = counts.get(title,0)+1
	var pieces := PackedStringArray()
	for title in counts:
		pieces.append(title if counts[title] == 1 else "%s ×%d" % [title,counts[title]])
	return ", ".join(pieces)


func _process(_delta: float) -> void:
	# Yield between batches so even two invincible teams can be cancelled.
	var deadline := Time.get_ticks_usec()+BUDGET_USEC
	var state := simulation.state
	while not state.outcome and state.tick < LIMIT:
		simulation.step()
		for event in simulation.events:
			metrics.record(event)
		simulation.events.clear()
		if Time.get_ticks_usec() >= deadline:
			break
	progress.value = state.tick
	status.text = "Simulating   ·   %.1f s" % (float(state.tick)/BattleState.HZ)
	if not state.outcome and state.tick < LIMIT:
		return
	set_process(false)
	status.hide()
	progress.hide()
	var health := [0,0]
	var capacity := [0,0]
	for unit in state.units:
		var side := int(unit.hostile)
		health[side] += unit.health
		capacity[side] += unit.max_health
	var result := {
		"configuration":configuration,
		"outcome":state.outcome if state.outcome else "Time limit",
		"lineup":party+"   vs   "+enemies,
		"seconds":float(state.tick)/BattleState.HZ,
		"dps":Metrics.rate(metrics.team.damage,state.tick),
		"healing":metrics.team.healing,
		"party_hp":100.0*health[0]/maxi(1,capacity[0]),
		"enemy_hp":100.0*health[1]/maxi(1,capacity[1])
	}
	_summary(result,119,"CURRENT")
	if previous:
		_summary(previous,262,"PREVIOUS")
		var changes := _changes(previous.configuration)
		var note := caption(self,changes,Rect2(48,719,1184,38),MINT,15)
		note.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		note.mouse_filter = MOUSE_FILTER_PASS
		note.tooltip_text = changes
	else:
		caption(self,"Change the setup and run another quick test to compare results here.",Rect2(73,284,1100,62),MUTED,17)
	_breakdown()
	finished.emit(result)


func _changes(before: Dictionary) -> String:
	var changes := PackedStringArray()
	var labels := {"hp":"health","instant":"cooldowns","unlimited":"resources","skills":"skill priority","ranks":"attributes"}
	for side in 2:
		var team := "Enemies" if side else "Party"
		var old: Array = before.teams[side]
		var current: Array = configuration.teams[side]
		if old.size() != current.size():
			changes.append("%s %d → %d units" % [team,old.size(),current.size()])
		for i in mini(old.size(),current.size()):
			var slot := "%s %d" % ["Enemy" if side else "Party",i+1]
			if old[i].id != current[i].id:
				changes.append("%s   %s → %s" % [slot,old[i].id,current[i].id])
				continue
			var fields := PackedStringArray()
			for key in current[i]:
				if old[i][key] != current[i][key]:
					fields.append(labels.get(key,key))
			if fields:
				changes.append(slot+"   "+", ".join(fields))
	if before.arena != configuration.arena:
		changes.append("Arena   %s → %s" % [before.arena.capitalize(),configuration.arena.capitalize()])
	return "Changes    ·    "+"     /     ".join(changes) if changes else "Same units, builds and arena as the previous test."


func _panel(y: int, height: int) -> void:
	var panel := Panel.new()
	panel.position = Vector2(48,y)
	panel.size = Vector2(1184,height)
	panel.add_theme_stylebox_override("panel",frame(PANEL,EDGE,9))
	add_child(panel)


func _summary(result: Dictionary, y: int, title: String) -> void:
	_panel(y,130)
	caption(self,title,Rect2(72,y+12,126,25),GOLD,14)
	var lineup := caption(self,result.lineup,Rect2(210,y+12,995,25),IVORY,16)
	lineup.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	lineup.mouse_filter = MOUSE_FILTER_PASS
	lineup.tooltip_text = result.lineup
	var labels := ["Result","Duration","Party DPS","Healing","Party HP","Enemy HP"]
	var values := [result.outcome,"%.2f s" % result.seconds,"%.1f" % result.dps,str(result.healing),"%.1f%%" % result.party_hp,"%.1f%%" % result.enemy_hp]
	for i in labels.size():
		var x := 72+i*192
		caption(self,labels[i],Rect2(x,y+48,175,23),MUTED,15)
		var tint: Color = {"Victory":MINT,"Defeat":ROSE}.get(result.outcome,GOLD)
		caption(self,values[i],Rect2(x,y+71,178,44),tint if i == 0 else IVORY,24,true)


func _breakdown() -> void:
	_panel(414,290)
	caption(self,"Party performance",Rect2(72,429,500,40),GOLD,22,true)
	var columns := [72,357,552,691,820,946,1072]
	var headings := ["Unit","End HP","Damage","Taken","Healing","Blocked","Interrupts"]
	for i in headings.size():
		caption(self,headings[i],Rect2(columns[i],477,140,26),MUTED,15)
	var pitch := mini(57, 186 / metrics.heroes.size())
	for index in metrics.heroes.size():
		var unit := simulation.state.units[index]
		var stats := metrics.heroes[index]
		var row := ["%d   ·   %s" % [index+1,unit.display_name],"%d / %d" % [unit.health,unit.max_health],stats.damage,stats.taken,stats.healing,stats.blocked,stats.interrupts]
		var y := 511+index*pitch
		var line := ColorRect.new()
		line.color = EDGE
		line.position = Vector2(72,y-1)
		line.size = Vector2(1136,1)
		add_child(line)
		for i in row.size():
			var color := ROSE if i == 1 and unit.health == 0 else IVORY
			caption(self,str(row[i]),Rect2(columns[i],y,270 if i == 0 else 150,mini(pitch-2,46)),color,15 if pitch < 26 else 17)
	if not previous:
		caption(self,"Team HP is the percentage of maximum health remaining. Results are kept until you leave the sandbox.",Rect2(48,719,1180,38),MUTED,15)
