extends Control

const Inspect = preload("res://app/inspect.gd")
var tips := Inspect.new()

signal edit_party
signal battle_created(state: BattleState)
signal open_menu
signal checkpoint(run_state)
signal expedition_result(state: BattleState)
signal expedition_discovery(id: StringName)
var expedition_party: RefCounted
const Adventure = preload("res://party/adventure.gd")
const Camp = preload("res://app/camp.gd")
const Knowledge = preload("res://app/skill_knowledge.gd")
var knowledge: Knowledge
var adventure: Adventure
var camp: Camp
var save_error := false:
	set(value):
		save_error = value
		if is_node_ready():
			$BattleView.save_error = value
			$BattleView.queue_redraw()

@export var encounter: EncounterDefinition
const ArenaDefinition = preload("res://combat/view/arena_definition.gd")
@export var preview_arena: ArenaDefinition
const ArenaRange = preload("res://combat/view/arena_range.gd")
@export var arena_ranges: Array[ArenaRange] = [preload("res://content/arenas/opening.tres")]
const RECAP_SECONDS := 1.5
const WALK_SECONDS := 3.0
var route: Array[EncounterDefinition] = []
var stage := 0
var recap_left := 0.0
var walk_left := 0.0
var last_results := {}
var battle: BattleSimulation
var paused := false
var speed := 1
var pause_button: Button
var speed_button: Button
@onready var orders = $BattleView/Orders


func _ready() -> void:
	resized.connect(_layout_header)
	_layout_header()
	add_child(tips)
	_button("Menu", 87, open_menu.emit)
	if not expedition_party:
		_button("Party", 94, edit_party.emit)
	pause_button = _button("Pause", 109, _pause)
	speed_button = _button("1×", 73, _speed)
	if not expedition_party:
		_button("Restart", 125, restart, true)
	else:
		$BattleView.expedition = true
	$BattleView.focus_requested.connect(_focus)
	orders.requested.connect(_request)
	orders.cancelled.connect(_cancel_order)
	if adventure:
		route = adventure.fights
		stage = adventure.completed
		_load_stage()
		if adventure.at_camp:
			_open_camp()
	else:
		restart()


func _layout_header() -> void:
	var zoom: float = $BattleView.header_zoom
	$Controls.scale = Vector2.ONE*zoom
	var width := 293.0 if expedition_party else 540.0
	$Controls.size.x = width
	$Controls.position = Vector2(size.x-(width+25)*zoom,17*zoom)


func _open_camp() -> void:
	tips.reset()
	tips.process_mode = Node.PROCESS_MODE_DISABLED
	camp = Camp.new()
	camp.run_state = adventure
	camp.confirmed.connect(_continue)
	camp.menu.connect(open_menu.emit)
	add_child(camp)


func _continue() -> void:
	remove_child(camp)
	camp.queue_free()
	camp = null
	tips.process_mode = Node.PROCESS_MODE_INHERIT
	adventure.at_camp = false
	checkpoint.emit(adventure)
	stage = adventure.completed
	_load_stage()
	walk_left = WALK_SECONDS
	$BattleView.travel(0.0)


func _request(hero: int, slot: int, target: int) -> void:
	var reason := battle.queue_skill(hero, slot, target)
	orders.feedback(reason, not reason.is_empty())
	$BattleView.refresh(battle.events)


func _cancel_order(id: int) -> void:
	battle.cancel_pending(id)
	$BattleView.refresh(battle.events)


func _focus(id: int) -> void:
	if battle.set_focus(-1 if battle.state.focus_id == id else id):
		$BattleView.refresh(battle.events)


func _button(title: String, width: int, action: Callable, primary := false) -> Button:
	var button := Button.new()
	button.name = title
	button.text = title
	button.custom_minimum_size.x = width
	button.add_theme_font_size_override("font_size", 17)
	for mode in ["normal","hover","pressed","disabled"]:
		var style := StyleBoxFlat.new()
		var color := Color("e5bc81") if primary else Color("1c293e")
		style.bg_color = color.lightened(0.14) if mode == "hover" else color
		style.set_corner_radius_all(5)
		style.set_border_width_all(1)
		style.border_color = Color("f5d69e") if primary else Color("40506a")
		button.add_theme_stylebox_override(mode,style)
		button.add_theme_color_override("font_" + ("" if mode == "normal" else mode+"_") + "color",Color("131925") if primary else Color("e5ebf7"))
	button.pressed.connect(action)
	$Controls.add_child(button)
	return button


func can_resume() -> bool:
	return camp != null or not battle.state.outcome or recap_left > 0.0


func restart() -> void:
	if expedition_party and battle:
		return
	if adventure:
		adventure.restart()
		route = adventure.fights
		checkpoint.emit(adventure)
	stage = 0
	_load_stage()


func _arena_for(fight: int) -> ArenaDefinition:
	if preview_arena:
		return preview_arena
	for entry in arena_ranges:
		if entry and fight >= entry.first and fight <= entry.last:
			return entry.level
	return null


func _load_stage() -> void:
	recap_left = 0.0
	walk_left = 0.0
	if adventure:
		encounter = adventure.current()
	elif route:
		encounter = route[stage]
	var selection: int = orders.hero.id if stage > 0 and orders.hero else 0
	var keep_log: bool = stage > 0 and $BattleView/Performance.showing_log
	paused = false
	pause_button.text = "Pause"
	pause_button.disabled = false
	var previous := battle.state if stage > 0 and not adventure else null
	battle = BattleSimulation.new(encounter,PriorityAI.new())
	battle_created.emit(battle.state)
	if expedition_party:
		if previous:
			expedition_party.carry_between_fights(battle.state,previous)
		else:
			expedition_party.apply(battle.state)
	if knowledge:
		battle.skill_resolved.connect(_resolved)
	if adventure:
		adventure.apply_resources(battle.state)
		$BattleView.adventure = adventure
		$BattleView.reward_text = ""
	elif previous and not expedition_party:
		battle.state.carry_party_from(previous)
	$BattleView.set_stage(stage,route,_arena_for(stage+1) if route else preview_arena)
	$BattleView.bind(battle.state, last_results.get(encounter.id, {}))
	if expedition_party:
		$BattleView/Field.revive(previous.fallen_heroes() if previous else expedition_party.fallen)
	elif adventure and not adventure.at_camp:
		$BattleView/Field.revive(adventure.fallen)
	orders.select_hero(selection)
	if keep_log:
		$BattleView/Performance.switch_mode()
	$BattleView.refresh(battle.events)


func _resolved(actor_id: int, id: StringName) -> void:
	if expedition_party and actor_id < battle.state.party_size:
		expedition_discovery.emit(id)
	if actor_id < battle.state.party_size and knowledge.discover(id):
		var skill := knowledge.entries[id].skill
		var template: CombatantDefinition = knowledge.catalog.playable().get(knowledge.group(skill))
		$BattleView.notify_discovery(skill,template.appearance.tint if template else Color("efc37b"))


func _pause() -> void:
	if can_resume():
		paused = not paused
		pause_button.text = "Resume" if paused else "Pause"


func _speed() -> void:
	set_speed(2 if speed == 1 else 1)


func set_speed(value: int) -> void:
	speed = value
	speed_button.text = "%d×" % speed


func _input(event: InputEvent) -> void:
	if camp:
		if event.is_action_pressed("ui_cancel"):
			open_menu.emit()
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if orders.skills.visible:
			orders.skills.hide()
		elif orders.aiming >= 0:
			orders.cancel_selection()
		else:
			open_menu.emit()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode >= KEY_1 and event.keycode <= KEY_9:
			orders.choose(event.keycode - KEY_1)
			get_viewport().set_input_as_handled()
			return
		match event.keycode:
			KEY_F1, KEY_F2, KEY_F3:
				orders.select_hero(event.keycode - KEY_F1)
			KEY_M:
				$BattleView/Performance.switch_mode()
			KEY_SPACE:
				_pause()
			KEY_R:
				restart()
			_:
				return
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if camp or paused or not is_finite(delta):
		return
	var remaining := delta * speed
	if battle.state.outcome:
		$BattleView.finish(remaining)
	if not can_resume():
		return
	while remaining > 0.0:
		if recap_left > 0.0:
			var elapsed := minf(recap_left,remaining)
			recap_left -= elapsed
			remaining -= elapsed
			if recap_left == 0.0:
				if adventure and adventure.at_camp:
					_open_camp()
					return
				stage += 1
				_load_stage()
				walk_left = WALK_SECONDS
				$BattleView.travel(0.0)
		elif walk_left > 0.0:
			var elapsed := minf(walk_left,remaining)
			walk_left -= elapsed
			remaining -= elapsed
			$BattleView.travel(1.0 - walk_left / WALK_SECONDS,WALK_SECONDS-walk_left)
		else:
			var previous_tick := battle.state.tick
			remaining = battle.advance(remaining)
			if previous_tick != battle.state.tick:
				$BattleView.refresh(battle.events)
			if not battle.state.outcome:
				return
			$BattleView.finish(remaining)
			last_results[encounter.id] = $BattleView/Performance.summary()
			if expedition_party and (battle.state.outcome != "Victory" or stage + 1 >= route.size()):
				pause_button.disabled = true
				expedition_result.emit(battle.state)
				return
			if adventure:
				var old := adventure.party.level
				adventure.resolve(stage,battle.state)
				checkpoint.emit(adventure)
				if battle.state.outcome == "Victory":
					$BattleView.reward_text = "+%d XP" % adventure.reward if adventure.reward else "Max level"
					if adventure.party.level > old:
						$BattleView.reward_text += "   ·   Level %d" % adventure.party.level
					if adventure.at_camp:
						$BattleView.next_title = "Party camp"
					$BattleView.queue_redraw()
					$BattleView/Result.queue_redraw()
			if battle.state.outcome != "Victory" or stage + 1 >= route.size():
				pause_button.disabled = true
				return
			recap_left = RECAP_SECONDS
