extends Control

@onready var feedback := get_node("/root/Feedback")

signal menu
const Campaign = preload("res://story/campaign.gd")
const Session = preload("res://app/story/session.gd")
const Screen = preload("res://app/story/screen.gd")
const BATTLE = preload("res://app/battle.tscn")
const Victory = preload("res://app/story/victory.gd")
const ARENAS := {"emerald_steppe":preload("res://content/arenas/emerald_steppe.tres"),
	"forest":preload("res://content/arenas/forest.tres"),
	"moonveil_road":preload("res://content/arenas/moonveil_road.tres"),
	"frostveil_pass":preload("res://content/arenas/frostveil_pass.tres"),
	"ashlands":preload("res://content/arenas/ashlands.tres"),
	"ruins":preload("res://content/arenas/ruins.tres")}

var game: Campaign
var invalid := false
var speed := 1
var page: Control

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_show_page()

func _clear() -> void:
	if page:
		remove_child(page)
		page.queue_free()

func _show_page(walk := false) -> void:
	_clear()
	if game and game.data and game.data.site and not game.dirty:
		_fight()
		if walk:
			page.start_walk()
		return
	feedback.ambience("night")
	var screen := Screen.new()
	screen.game = game
	screen.invalid = invalid
	screen.menu.connect(menu.emit)
	screen.launch.connect(_show_page)
	page = screen
	add_child(page)

func _fight() -> void:
	var session := Session.new(game)
	var fight := BATTLE.instantiate()
	var site := game.current_mission()
	fight.session = session
	fight.preview_arena = ARENAS[site.arena]
	fight.open_menu.connect(menu.emit)
	session.completed.connect(_result)
	page = fight
	add_child(fight)
	fight.set_speed(speed)

func _result(state: BattleState) -> void:
	speed = page.speed
	if state.outcome == "Victory" and not game.dirty:
		page.get_node("BattleView/Result").hide()
		page.result_ready.connect(_show_rewards,CONNECT_ONE_SHOT)
		return
	page.save_error = game.dirty
	var panel := PanelContainer.new()
	page.add_child(panel)
	panel.set_anchors_preset(PRESET_CENTER)
	panel.offset_left = -390
	panel.offset_right = 390
	panel.offset_top = 78
	panel.offset_bottom = 172
	var style := StyleBoxFlat.new()
	style.bg_color = Color("0b1425f8")
	style.set_corner_radius_all(8)
	style.set_content_margin_all(12)
	panel.add_theme_stylebox_override("panel",style)
	var stack := VBoxContainer.new()
	panel.add_child(stack)
	var report := Label.new()
	report.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	report.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	report.text = "Save failed. Retry before continuing." if game.dirty else game.data.message
	report.add_theme_color_override("font_color",Color("efc37b"))
	stack.add_child(report)
	var next := Button.new()
	next.name = "Continue"
	next.custom_minimum_size.y = 38
	next.text = "Retry save" if game.dirty else "Return to village"
	next.pressed.connect(_continue)
	stack.add_child(next)

func _show_rewards(elapsed: float) -> void:
	var rewards := Victory.new()
	rewards.setup(game)
	rewards.recap_elapsed = elapsed
	rewards.continued.connect(_continue)
	page.add_child(rewards)

func _continue() -> void:
	if not game.dirty or game.save():
		_show_page(true)
