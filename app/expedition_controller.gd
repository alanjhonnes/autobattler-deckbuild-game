extends Control

@onready var feedback := get_node("/root/Feedback")

signal menu
signal started

const Run = preload("res://expedition/run.gd")
const Atlas = preload("res://expedition/atlas.gd")
const Screen = preload("res://app/expedition/screen.gd")
const SetupScreen = preload("res://app/expedition/setup.gd")
const MapScreen = preload("res://app/expedition/map.gd")
const PartyScreen = preload("res://app/expedition/party.gd")
const RewardScreen = preload("res://app/expedition/rewards.gd")
const SummaryScreen = preload("res://app/expedition/summary.gd")
const Knowledge = preload("res://app/skill_knowledge.gd")
const BATTLE = preload("res://app/battle.tscn")

var game := Run.new()
var knowledge: Knowledge
var speed := 1
var ui: Screen
var fight: Control
var atlas: Atlas:
	get: return ui.atlas if ui is MapScreen else null
var selected := -1
var inspected := ""
var editing := false
var failure := false
var config_seed := randi_range(1,999999999)
var count := 32
var difficulty := 0
var flags := []
var starter := "Warrior"
var starting_secondary := ""
var starting_weapon := ""
var starting_passive := ""
var starting_bar := []
var skill_slot := -1
var scroll := 0
var loadout_scroll := 0
var attributes := false
var compatible := false
var search := ""
var show_legacy := false
var map_zoom := 1.0
var map_focus := Vector2.ZERO
var map_report := {}
var reward_index := 0
var reward_scroll := 0

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	get_viewport().size_changed.connect(_resize)
	_render()

func _resize() -> void:
	if not fight or failure:
		_render()

func _render() -> void:
	var previous: Script
	var focus_key := ""
	if ui:
		previous = ui.get_script()
		var focus := get_viewport().gui_get_focus_owner()
		if focus and ui.is_ancestor_of(focus):
			focus_key = String(focus.name)
			if focus.get_parent().name.begins_with("Slot"):
				focus_key = String(focus.get_parent().name)+"/"+focus_key
		if ui is MapScreen:
			map_zoom = atlas.terrain.zoom
			map_focus = atlas.terrain.focus
			if selected==ui.selected:
				map_report = {"node":selected,"tab":ui.tab,"expanded":ui.expanded,"scroll":ui.report.scroll_vertical}
		remove_child(ui)
		ui.queue_free()
	if game.blocked or failure or show_legacy or game.phase in ["victory","defeat"]:
		ui = SummaryScreen.new()
	elif game.phase=="setup":
		ui = SetupScreen.new()
	elif game.phase=="fight":
		ui = Screen.new()
		add_child(ui)
		_battle()
		return
	elif editing or game.phase=="camp":
		ui = PartyScreen.new()
	elif game.phase in ["legacy","reward"]:
		ui = RewardScreen.new()
	else:
		ui = MapScreen.new()
	add_child(ui)
	ui.open(self,game)
	if previous and previous != ui.get_script():
		Screen.enter(ui)
	if not fight:
		feedback.ambience("night")
	if focus_key and previous==ui.get_script():
		var item := ui.find_child(focus_key.get_slice("/",0),true,false)
		if item and "/" in focus_key:
			item = item.get_node_or_null(focus_key.get_slice("/",1))
		if item is Control and item.focus_mode==FOCUS_ALL and not (item is BaseButton and item.disabled):
			item.grab_focus.call_deferred()

func _save() -> void:
	failure = not game.save()
	if fight and not failure:
		if game.phase == "fight":
			ui.hide()
			fight.show()
			fight.process_mode = Node.PROCESS_MODE_INHERIT
		else:
			_leave_fight()
		return
	_render()

func _legacy() -> void:
	show_legacy = not show_legacy
	_render()

func _toggle(i: int) -> void:
	if i in flags:
		flags.erase(i)
	else:
		flags.append(i)
	_render()

func _begin() -> void:
	game.start(config_seed,count,difficulty,flags,starter,"",starting_secondary,starting_weapon,starting_bar,starting_passive)
	started.emit()
	selected = -1
	inspected = starter
	map_zoom = 1.0
	map_focus = Vector2.ZERO
	map_report.clear()
	attributes = false
	compatible = false
	search = ""
	scroll = 0
	loadout_scroll = 0
	_save()

func _commit(id: int, expected := -1) -> void:
	if game.commit(id,expected):
		selected = -1
		map_report.clear()
		reward_index = 0
		reward_scroll = 0
		_save()

# Keep the saved arena key stable for expeditions committed before the elite variant.
static func _arena(key: String, kind: String) -> Resource:
	match key:
		"forest":
			return preload("res://content/arenas/forest.tres")
		"ashlands":
			if kind == "Elite":
				return preload("res://content/arenas/crimson.tres")
			return preload("res://content/arenas/ashlands.tres")
		"ruins":
			return preload("res://content/arenas/ruins.tres")
		"waystation":
			return preload("res://content/arenas/waystation.tres")
	return preload("res://combat/view/arena.gd").DEFAULT

func _battle() -> void:
	ui.hide()
	fight = BATTLE.instantiate()
	fight.session = preload("res://app/expedition_session.gd").new(game.party)
	fight.route = game.combat_route(game.node)
	fight.session.boss_finale = game.world.sites[game.node].kind == "Boss"
	fight.preview_arena = _arena(game.commitment.arena,game.world.sites[game.node].kind)
	fight.knowledge = knowledge
	fight.open_menu.connect(menu.emit)
	fight.session.discovered.connect(_discover)
	fight.session.completed.connect(_result)
	add_child(fight)
	fight.set_speed(speed)

func _discover(id: StringName) -> void:
	if game.discover(String(id)) and not game.save():
		_block_battle()

func _block_battle() -> void:
	failure = true
	fight.process_mode = Node.PROCESS_MODE_DISABLED
	fight.hide()
	_render()

func _result(state: BattleState) -> void:
	var previous_level: int = game.party.setup.level
	if game.resolve(state):
		speed = fight.speed
		if failure or not game.save():
			_block_battle()
			return
		if state.outcome == "Victory":
			fight.session.gain_cue = "level" if game.party.setup.level > previous_level else "xp"
			fight.result_ready.connect(_show_continue,CONNECT_ONE_SHOT)
		else:
			_show_continue(0.)

func _show_continue(_elapsed: float) -> void:
	if fight:
		var next := Button.new()
		next.name = "Continue"
		next.text = "Choose reward" if game.phase=="reward" else "Choose legacy" if game.phase=="legacy" else "View expedition"
		next.add_theme_font_size_override("font_size",17)
		ui.dress(next,true)
		next.pressed.connect(_leave_fight)
		fight.add_child(next)
		next.set_anchors_preset(PRESET_CENTER)
		next.anchor_top = 0.76
		next.anchor_bottom = 0.76
		next.offset_left = -116
		next.offset_right = 116
		next.offset_top = 0
		next.offset_bottom = 48

func _leave_fight() -> void:
	remove_child(fight)
	fight.queue_free()
	fight = null
	if failure:
		_save()
	else:
		_render()

func _new_run() -> void:
	game.phase = "setup"
	config_seed = randi_range(1,999999999)
	_render()

func _claim(option: String, expected := -1) -> void:
	if game.claim(option,expected):
		match option.get_slice(" ",0):
			"Recruit","Unlock": feedback.play("recruit")
			"Take","Learn","Train": feedback.play("learn")
			"Recover": feedback.play("heal")
			"Risk": feedback.play("xp")
		_save()

func _edit() -> void:
	editing = true
	_render()

func _inspect(hero: String) -> void:
	inspected = hero
	loadout_scroll = 0
	_render()

func _swap(hero: String) -> void:
	if game.phase == "camp" and hero in game.party.active and inspected not in game.party.active:
		game.party.active[game.party.active.find(hero)] = inspected
		scroll = 0
		_save()

func _secondary(id: String) -> void:
	game.party.setup.set_secondary(inspected,"" if id == "None" else id)
	_save()

func _weapon(id: String) -> void:
	game.party.setup.set_weapon(inspected,id)
	_save()

func _rank(key: String,step: int) -> void:
	if game.party.setup.builds[inspected].adjust(key,step):
		_save()

func _manual(key: StringName) -> void:
	game.party.setup.toggle_manual(key)
	_save()

func _move(key: StringName, index: int) -> void:
	if game.party.setup.equip(inspected,key,index):
		_save()

func _remove(key: StringName) -> void:
	game.party.setup.unequip(key)
	_save()

func _equip(key: StringName) -> void:
	if game.party.setup.equip(inspected,key):
		_save()

func _back() -> void:
	editing = false
	game.phase = "atlas"
	_save()

func _unhandled_input(event: InputEvent) -> void:
	if not fight and not failure and event.is_action_pressed("ui_cancel"):
		if game.phase=="setup" and skill_slot>=0:
			skill_slot = -1
			_render()
		elif show_legacy:
			_legacy()
		elif editing or game.phase=="camp":
			_back()
		else:
			menu.emit()
