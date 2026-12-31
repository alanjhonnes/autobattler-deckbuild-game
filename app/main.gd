extends Control

@onready var feedback := get_node("/root/Feedback")

const Adventure = preload("res://party/adventure.gd")
const Store = preload("res://app/save_store.gd")
const Knowledge = preload("res://app/skill_knowledge.gd")
const Codex = preload("res://app/skill_codex.gd")
var knowledge: Knowledge
var checkpoint: Adventure
var run_path: String:
	get: return save_path + ".run" if save_path else ""

const Setup = preload("res://party/party_setup.gd")
const MENU := preload("res://app/main_menu.tscn")
const EDITOR := preload("res://party/party_editor.tscn")
const BATTLE := preload("res://app/battle.tscn")

@export var encounter: EncounterDefinition
var save_path := "user://practice_party_v2.json"
var setup: Setup
var screen: Control
var suspended: Control
var expedition_screen: Control
var speed := 1
var selected := ""
var save_error := false
var last_results := {}


func _fit_desktop() -> void:
	var window := get_window()
	if DisplayServer.get_name() == "headless" or window.is_embedded() or window.mode != Window.MODE_WINDOWED:
		return
	var desktop := DisplayServer.screen_get_usable_rect(window.current_screen)
	var borders := window.get_size_with_decorations() - window.size
	var available := desktop.size - borders
	if available.x > 0 and available.y > 0 and (window.size.x > available.x or window.size.y > available.y):
		window.size = window.size.min(available)
		window.position = desktop.position + (desktop.size-window.size)/2


func _ready() -> void:
	_fit_desktop()
	var errors := Setup.CATALOG.validate()
	assert(errors.is_empty(), "\n".join(errors))
	setup = Setup.new(encounter)
	var volumes := {}
	if save_path:
		for suffix in ["",".bak"]:
			var data := Store.read(save_path + suffix)
			if not data.get("audio") is Dictionary or (data.get("speed") != 1 and data.get("speed") != 2):
				continue
			if data.audio.has_all(feedback.DEFAULTS.keys()) and setup.restore(data):
				volumes = data.audio
				speed = int(data.speed)
				_show_fps(data.get("show_fps",false) == true)
				break
		for suffix in ["",".bak"]:
			var saved := Store.read(run_path + suffix)
			if saved.get("version") == 2 and saved.get("finished") == true:
				break
			if saved:
				var candidate := Adventure.new(setup)
				if candidate.restore(saved):
					checkpoint = candidate
					break
	feedback.restore(volumes)
	feedback.settings_changed.connect(_save)
	knowledge = Knowledge.new(setup.catalog)
	knowledge.load_profile(save_path+".knowledge" if save_path else "")
	selected = setup.formation[0]
	show_menu()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and feedback:
		feedback.flush_settings()

func _save() -> void:
	if save_path.is_empty():
		return
	var data := setup.serialize()
	data.speed = speed
	data.show_fps = $Overlay/FPS.visible
	data.audio = feedback.levels.duplicate()
	save_error = not Store.write(save_path,data)


func _checkpoint(run_state: Adventure) -> void:
	checkpoint = null if run_state.finished else run_state
	save_error = not Store.write(run_path,run_state.serialize())
	screen.save_error = save_error


func _show(next: Control) -> void:
	if screen:
		feedback.flush_settings()
		preload("res://app/screen.gd").retire(screen)
	screen = next
	add_child(screen)
	preload("res://app/screen.gd").enter(screen)


func _leave_battle() -> void:
	if screen.can_resume():
		suspended = screen
		suspended.hide()
		suspended.process_mode = Node.PROCESS_MODE_DISABLED
		screen = null


func _resume() -> void:
	if not suspended:
		_open_run(checkpoint)
		return
	remove_child(screen)
	screen.queue_free()
	screen = suspended
	suspended = null
	screen.process_mode = Node.PROCESS_MODE_INHERIT
	screen.show()
	screen.restore_ambience()


func _discard_suspended() -> void:
	if suspended:
		remove_child(suspended)
		suspended.queue_free()
		suspended = null


func show_menu(active_tool := "") -> void:
	feedback.stop_combat()
	feedback.ambience("night")
	var menu := MENU.instantiate()
	menu.can_resume = suspended != null or checkpoint != null
	menu.resume.connect(_resume)
	menu.expedition.connect(_expedition)
	menu.story.connect(_story)
	menu.new_story.connect(_story.bind(true))
	menu.new_expedition.connect(_expedition.bind(true))
	menu.story_active = story != null and not story.data.is_empty()
	if not story and save_path:
		menu.story_active = FileAccess.file_exists(save_path+".story") or FileAccess.file_exists(save_path+".story.bak")
	menu.expedition_active = expedition_screen != null
	if save_path and not expedition_screen:
		for suffix in [".expedition",".expedition.bak"]:
			if FileAccess.file_exists(save_path+suffix):
				menu.expedition_active = true
			var saved := Store.read(save_path+suffix)
			if saved.has("phase"):
				menu.expedition_finished = saved.phase in ["victory","defeat"]
				break
	menu.speed = speed
	menu.show_fps = $Overlay/FPS.visible
	menu.fps_changed.connect(_set_fps)
	menu.save_error = save_error or knowledge.save_error
	menu.unread = knowledge.unread.size()
	menu.codex.connect(show_codex)
	if OS.is_debug_build():
		menu.active_tool = active_tool
		menu.tool_selected.connect(_show_tool)
	menu.configure.connect(show_party)
	menu.play.connect(start_battle)
	menu.speed_changed.connect(_set_speed)
	_show(menu)


func _show_tool(key: String) -> void:
	var tool = load(screen.TOOLS[key][1]).new()
	tool.closed.connect(show_menu.bind(key))
	_show(tool)


const Campaign = preload("res://story/campaign.gd")
var story: Campaign

func _story(fresh := false) -> void:
	var page := preload("res://app/story/controller.gd").new()
	var slot := save_path+".story" if save_path else ""
	if fresh:
		page.game = Campaign.new()
		page.game.path = slot
	elif not story:
		story = Campaign.new()
		if not story.load_slot(slot):
			page.invalid = true
			story = null
	if not fresh:
		page.game = story
	page.speed = speed
	page.menu.connect(_leave_story)
	_show(page)


func _leave_story() -> void:
	if screen.game and not screen.game.data.is_empty():
		story = screen.game
	show_menu()


func _expedition(fresh := false) -> void:
	if expedition_screen and not fresh:
		remove_child(screen)
		screen.queue_free()
		screen = expedition_screen
		expedition_screen = null
		screen.process_mode = Node.PROCESS_MODE_INHERIT
		screen.show()
		if screen.fight:
			screen.fight.restore_ambience()
		return
	var page := preload("res://app/expedition_controller.gd").new()
	var slot := save_path+".expedition" if save_path else ""
	if fresh:
		page.game.path = slot
		page.started.connect(_discard_expedition, CONNECT_ONE_SHOT)
	else:
		page.game.load_slot(slot)
	page.knowledge = knowledge
	page.speed = speed
	page.menu.connect(_leave_expedition)
	_show(page)


func _discard_expedition() -> void:
	if expedition_screen:
		expedition_screen.queue_free()
		expedition_screen = null


func _leave_expedition() -> void:
	if screen.game.phase not in ["victory","defeat","setup"]:
		expedition_screen = screen
		screen.hide()
		screen.process_mode = Node.PROCESS_MODE_DISABLED
		screen = null
	show_menu()


func _refresh_fps() -> void:
	$Overlay/FPS.text = "%d FPS" % Engine.get_frames_per_second()


func _show_fps(enabled: bool) -> void:
	$Overlay/FPS.visible = enabled
	if enabled:
		_refresh_fps()
		$Overlay/Refresh.start()
	else:
		$Overlay/Refresh.stop()


func _set_fps(enabled: bool) -> void:
	_show_fps(enabled)
	_save()
	screen.save_error = save_error
	screen.get_node("Art").queue_redraw()


func _set_speed(value: int) -> void:
	speed = value
	_save()
	screen.save_error = save_error


func show_codex() -> void:
	var page := Codex.new()
	page.name = "SkillCodex"
	page.knowledge = knowledge
	page.back.connect(show_menu)
	_show(page)


func show_party() -> void:
	var editor := EDITOR.instantiate()
	editor.setup = setup
	editor.active = selected
	editor.save_error = save_error
	editor.changed.connect(_save_party)
	editor.back.connect(show_menu)
	editor.play.connect(start_battle)
	editor.selected.connect(_select)
	_show(editor)


func _save_party() -> void:
	_save()
	screen.save_error = save_error


func _select(hero: String) -> void:
	selected = hero


func start_battle() -> void:
	_open_run(Adventure.new(setup))
	_checkpoint(screen.session.run)


func _open_run(run_state: Adventure) -> void:
	_discard_suspended()
	var arena := BATTLE.instantiate()
	var session := preload("res://app/adventure_session.gd").new(run_state)
	arena.session = session
	arena.knowledge = knowledge
	session.checkpoint.connect(_checkpoint)
	arena.last_results = last_results
	arena.edit_party.connect(_leave_battle)
	arena.edit_party.connect(show_party)
	arena.open_menu.connect(_leave_battle)
	arena.open_menu.connect(show_menu)
	_show(arena)
	arena.set_speed(speed)
