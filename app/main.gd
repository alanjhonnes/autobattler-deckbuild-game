extends Control

const Adventure = preload("res://party/adventure.gd")
const Store = preload("res://app/save_store.gd")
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
var speed := 1
var selected := ""
var save_error := false
var last_results := {}


func _ready() -> void:
	var errors := Setup.CATALOG.validate()
	assert(errors.is_empty(), "\n".join(errors))
	setup = Setup.new(encounter)
	if save_path:
		for suffix in ["",".bak"]:
			var data := Store.read(save_path + suffix)
			if setup.restore(data):
				speed = 2 if data.get("speed") == 2 else 1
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
	selected = setup.formation[0]
	show_menu()


func _save() -> void:
	if save_path.is_empty():
		return
	var data := setup.serialize()
	data.speed = speed
	save_error = not Store.write(save_path,data)


func _checkpoint(run_state: Adventure) -> void:
	checkpoint = null if run_state.finished else run_state
	save_error = not Store.write(run_path,run_state.serialize())
	screen.save_error = save_error


func _show(next: Control) -> void:
	if screen:
		remove_child(screen)
		screen.queue_free()
	screen = next
	add_child(screen)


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


func _discard_suspended() -> void:
	if suspended:
		remove_child(suspended)
		suspended.queue_free()
		suspended = null


func show_menu() -> void:
	var menu := MENU.instantiate()
	menu.can_resume = suspended != null or checkpoint != null
	menu.resume.connect(_resume)
	menu.speed = speed
	menu.save_error = save_error
	menu.configure.connect(show_party)
	menu.play.connect(start_battle)
	menu.speed_changed.connect(_set_speed)
	_show(menu)


func _set_speed(value: int) -> void:
	speed = value
	_save()
	screen.save_error = save_error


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
	_checkpoint(screen.adventure)


func _open_run(run_state: Adventure) -> void:
	_discard_suspended()
	var arena := BATTLE.instantiate()
	arena.adventure = run_state
	arena.checkpoint.connect(_checkpoint)
	arena.last_results = last_results
	arena.edit_party.connect(_leave_battle)
	arena.edit_party.connect(show_party)
	arena.open_menu.connect(_leave_battle)
	arena.open_menu.connect(show_menu)
	_show(arena)
	arena.set_speed(speed)
