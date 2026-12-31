extends Control

@onready var feedback := get_node("/root/Feedback")

const Inspect = preload("res://app/inspect.gd")
var tips := Inspect.new()

signal result_ready(recap_elapsed: float)
var finish_left := 0.
var finish_length := 0.
var boss_finish := false
var auto_recap := false
var offset := Vector2.ZERO

signal edit_party
signal battle_created(state: BattleState)
signal open_menu
const Session = preload("res://app/battle_session.gd")
var session: Session = Session.new()
const Knowledge = preload("res://app/skill_knowledge.gd")
var knowledge: Knowledge
var camp: Control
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
@export var arena_ranges: Array[ArenaRange] = [
	preload("res://content/arenas/opening.tres"),
	preload("res://content/arenas/second_leg.tres")
]
const RECAP_SECONDS := 1.5
const ContinueButton = preload("res://app/continue_button.gd")
var continue_button := ContinueButton.new()
const WALK_SECONDS := 3.0
var route: Array[EncounterDefinition] = []
var stage := 0
var recap_left: float:
	get: return continue_button.remaining
	set(value): continue_button.remaining = value
var walk_left := 0.0
var last_results := {}
var battle: BattleSimulation
var policy := PriorityAI.new()
var paused := false
var speed := 1
var pause_button: Button
var speed_button: Button
@onready var orders = $BattleView/Orders


func _ready() -> void:
	resized.connect(_layout_header)
	_layout_header()
	add_child(tips)
	continue_button.name = "RecapContinue"
	add_child(continue_button)
	continue_button.set_anchors_preset(PRESET_CENTER)
	continue_button.offset_left = -135
	continue_button.offset_right = 135
	continue_button.offset_top = 85
	continue_button.offset_bottom = 131
	continue_button.text = "Continue"
	continue_button.pressed.connect(_advance_recap)
	_button("Menu", 87, open_menu.emit)
	if session.allow_party:
		_button("Party", 94, edit_party.emit)
	pause_button = _button("Pause", 109, _pause)
	speed_button = _button("1×", 73, _speed)
	if session.allow_restart:
		_button("Restart", 125, restart, true)
	$BattleView.banner = session.banner
	$BattleView.focus_requested.connect(_focus)
	orders.requested.connect(_request)
	orders.cancelled.connect(_cancel_order)
	if session.route:
		route = session.route
	stage = session.start
	_load_stage()
	_open_intermission()


func _layout_header() -> void:
	var zoom: float = $BattleView.header_zoom
	$Controls.scale = Vector2.ONE*zoom
	var width := 293.0 + (104 if session.allow_party else 0) + (143 if session.allow_restart else 0)
	$Controls.size.x = width
	$Controls.position = Vector2(size.x-(width+25)*zoom,17*zoom)


func _open_intermission() -> bool:
	camp = session.intermission()
	if not camp:
		return false
	tips.reset()
	tips.process_mode = Node.PROCESS_MODE_DISABLED
	camp.connect("confirmed",_continue)
	camp.connect("menu",open_menu.emit)
	add_child(camp)
	restore_ambience()
	preload("res://app/screen.gd").enter(camp)
	return true


func _continue() -> void:
	remove_child(camp)
	camp.queue_free()
	camp = null
	tips.process_mode = Node.PROCESS_MODE_INHERIT
	stage = session.resume()
	_load_stage()
	start_walk()


func start_walk() -> void:
	walk_left = WALK_SECONDS
	$BattleView.travel(0.0)


func _request(hero: int, slot: int, target: int) -> void:
	var reason := battle.queue_skill(hero, slot, target)
	if reason:
		feedback.play("reject")
	orders.feedback(reason, not reason.is_empty())
	$BattleView.refresh(battle.events)


func _cancel_order(id: int) -> void:
	battle.cancel_pending(id)
	$BattleView.refresh(battle.events)


func _focus(id: int) -> void:
	if battle.set_focus(-1 if battle.state.focus_id == id else id):
		$BattleView.refresh(battle.events)
		if battle.state.focus_id >= 0:
			$BattleView.cards[battle.state.focus_id].confirm_focus()
			feedback.play("focus")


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
	return camp != null or not battle.state.outcome or recap_left > 0.0 or (finish_left > 0. and auto_recap)


func restart() -> void:
	if not session.allow_restart and battle:
		return
	session.route = route
	session.restart()
	route = session.route
	stage = 0
	_load_stage()


func _arena_for(fight: int) -> ArenaDefinition:
	if preview_arena:
		return preview_arena
	for entry in arena_ranges:
		if entry and fight >= entry.first and fight <= entry.last:
			return entry.level
	return null


func restore_ambience() -> void:
	var key: String = $BattleView/Arena.level.resource_path.get_file().get_basename()
	var arena := key
	if key == "crimson":
		key = "ashlands"
	elif key == "moonveil_road":
		key = "night"
		arena = "forest"
	elif key == "frostveil_pass":
		key = "night"
		arena = "emerald_steppe"
	feedback.ambience("night" if camp or key=="waystation" else key, camp == null, arena)

func _load_stage() -> void:
	finish_left = 0.
	_shift_arena(Vector2.ZERO)
	$BattleView/Result.show()
	$BattleView/Result.modulate.a = 1.
	feedback.stop_combat()
	recap_left = 0.0
	continue_button.hide()
	walk_left = 0.0
	session.route = route
	session.reward = ""
	session.next_label = ""
	if route:
		encounter = session.current(stage)
	var selection: int = orders.hero.id if stage > 0 and orders.hero else 0
	var performance_tab: int = $BattleView/Performance.current_tab
	paused = false
	$BattleView.charge_player.stream_paused = false
	pause_button.text = "Pause"
	pause_button.disabled = false
	var previous := battle.state if stage > 0 and battle else null
	battle = BattleSimulation.new(encounter,policy)
	battle_created.emit(battle.state)
	session.prepare(battle.state,previous)
	battle.skill_resolved.connect(_resolved)
	$BattleView.progress_info = session.header()
	$BattleView.reward_text = ""
	$BattleView.enemy_level = encounter.enemy_level
	$BattleView.set_stage(stage,route,_arena_for(stage+1) if route else preview_arena)
	restore_ambience()
	if session.display_count:
		$BattleView.stage_index = session.display_index
		$BattleView.stage_count = session.display_count
	$BattleView.bind(battle.state, last_results.get(encounter.id, {}))
	if session.fallen:
		$BattleView/Field.revive(session.fallen)
	orders.select_hero(selection)
	if stage > 0:
		$BattleView/Performance.select_tab(performance_tab)
	$BattleView.refresh(battle.events)


func _resolved(actor_id: int, id: StringName) -> void:
	if actor_id < battle.state.party_size:
		session.discovered.emit(id)
	if actor_id < battle.state.party_size and knowledge and knowledge.discover(id):
		var skill := knowledge.entries[id].skill
		var template: CombatantDefinition = knowledge.catalog.playable().get(knowledge.group(skill))
		feedback.play("learn")
		$BattleView.notify_discovery(skill,template.appearance.tint if template else Color("efc37b"))


func _pause() -> void:
	if can_resume():
		paused = not paused
		$BattleView.charge_player.stream_paused = paused
		pause_button.text = "Resume" if paused else "Pause"


func _speed() -> void:
	set_speed(2 if speed == 1 else 1)


func set_speed(value: int) -> void:
	speed = value
	speed_button.text = "%d×" % speed


func _input(event: InputEvent) -> void:
	if finish_left > 0. and not paused:
		var click: bool = event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed
		if event.is_action_pressed("ui_accept") or (click and $BattleView/Field.get_global_rect().has_point(event.position)):
			get_viewport().set_input_as_handled()
			_reveal()
			return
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
			KEY_F1, KEY_F2, KEY_F3, KEY_F4, KEY_F5, KEY_F6, KEY_F7, KEY_F8, KEY_F9:
				if event.keycode - KEY_F1 >= battle.state.party_size:
					return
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


func _advance_recap() -> void:
	continue_button.hide()
	recap_left = 0.0
	if _open_intermission():
		return
	stage += 1
	_load_stage()
	start_walk()


# Move scenery and actors together. Nameplates, commands and HUD stay still.
func _shift_arena(value: Vector2) -> void:
	for layer in [$BattleView/Arena,$BattleView/Field]:
		layer.position += value-offset
	offset = value

func _begin_finish() -> void:
	boss_finish = session.boss_finale and stage == maxi(0,route.size()-1)
	finish_length = (1.2 if speed==1 else .8) if boss_finish else (.35 if speed==1 else .18)
	finish_left = finish_length
	$BattleView/Result.hide()
	var last: BattleEvent = battle.events.back()
	if last.kind == BattleEvent.END:
		$BattleView/Field.finishing_blow(last.target_id,boss_finish)
	feedback.play("boss_hit" if boss_finish else "finish")

func _advance_finish(seconds: float) -> float:
	var elapsed := minf(finish_left,seconds)
	finish_left -= elapsed
	if finish_left <= 0.:
		_reveal()
	else:
		var age := finish_length-finish_left
		$BattleView/Field.set_finish_progress(age/finish_length)
		var strength := (6. if boss_finish else 3.)*exp(-age*(5. if boss_finish else 14.))
		_shift_arena((Vector2(cos(age*49.),sin(age*62.))*strength).round())
	return elapsed

func _reveal() -> void:
	var spent := finish_length-finish_left if not boss_finish else 0.
	finish_left = 0.
	_shift_arena(Vector2.ZERO)
	$BattleView/Field.set_finish_progress(1.)
	$BattleView/Result.show()
	preload("res://app/screen.gd").enter($BattleView/Result,"tab")
	feedback.play("boss_win" if boss_finish else "victory")
	if session.gain_cue:
		feedback.play(session.gain_cue)
	if auto_recap:
		pause_button.disabled = false
		continue_button.start(RECAP_SECONDS-spent*speed)
	result_ready.emit(spent)

func _process(delta: float) -> void:
	if camp or paused or not is_finite(delta):
		return
	var remaining := delta * speed
	if battle.state.outcome:
		$BattleView.finish(remaining)
	while remaining > 0.0:
		if finish_left > 0.:
			remaining -= _advance_finish(remaining/speed)*speed
			if finish_left > 0.:
				return
		elif not can_resume():
			return
		elif recap_left > 0.0:
			var elapsed := continue_button.advance(remaining)
			if elapsed == 0.0:
				return
			remaining -= elapsed
			if recap_left == 0.0:
				_advance_recap()
				if camp:
					return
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
			pause_button.disabled = true
			if battle.state.outcome == "Victory":
				_begin_finish()
			else:
				feedback.play("defeat")
			auto_recap = session.finish(stage,battle.state)
			$BattleView.progress_info = session.header()
			$BattleView.reward_text = session.reward
			if session.next_label:
				$BattleView.next_title = session.next_label
			$BattleView.queue_redraw()
			$BattleView/Result.queue_redraw()
			if save_error and finish_left > 0.:
				_reveal()
			if not finish_left:
				return
