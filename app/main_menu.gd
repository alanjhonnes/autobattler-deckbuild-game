extends "res://app/screen.gd"

@onready var feedback := get_node("/root/Feedback")

signal codex
signal tool_selected(key: String)
signal expedition
signal story
signal new_story
signal new_expedition
var expedition_finished := false
var story_active := false
var expedition_active := false
var unread := 0
signal configure
signal play
signal resume
signal speed_changed(value: int)

var can_resume := false

var speed := 1
var save_error := false
var settings := false
var active_tool := ""
var time := 0.0

# Each debug screen emits closed when returning to this list.
const TOOLS := {
	"BattleSandbox": ["Battle Sandbox", "res://app/dev/battle_sandbox.gd"],
	"AIInspector": ["AI & Skill Priority Inspector", "res://app/dev/ai_inspector.gd"],
	"ArenaViewer": ["Arena Viewer", "res://app/dev/arena_viewer.gd"],
	"CharacterViewer": ["Character & Animation", "res://app/dev/character_viewer.gd"],
	"VfxLab": ["VFX & Game Feel", "res://app/dev/vfx_lab.gd"],
	"AudioLab": ["Audio Lab", "res://app/dev/audio_lab.gd"],
}


func _ready() -> void:
	$Cleric.profile = preload("res://content/actors/cleric.tres")
	$Ranger.profile = preload("res://content/actors/ranger.tres")
	$Warrior.profile = preload("res://content/actors/warrior.tres")
	$Art.draw.connect(_paint)
	get_viewport().size_changed.connect(_layout)
	_layout()
	_buttons()


func _layout() -> void:
	fit_screen(800,1280)
	var extra := size.x-1280
	$Art.position = Vector2(extra*.12,(size.y-800)*.5)
	$Buttons.position = $Art.position
	$Landscape.scale = Vector2.ONE*2.1*maxf(size.y/800.,size.x/2100.)
	$Landscape.position = Vector2(-490,-163)*($Landscape.scale.x/2.1)
	$Cleric.position = Vector2(595+extra*.41,size.y*.88)
	$Ranger.position = Vector2(790+extra*.61,size.y*.835)
	$Warrior.position = Vector2(1020+extra*.84,size.y*.90)
	$Art.queue_redraw()


func _buttons() -> void:
	for child in $Buttons.get_children():
		$Buttons.remove_child(child)
		child.queue_free()
	if active_tool:
		_tool_buttons()
	elif settings:
		_audio_controls()
		button($Buttons,"Speed","Starting speed     %d×" % speed,Rect2(92,340,400,54),_toggle_speed)
		button($Buttons,"Back","Back to menu",Rect2(92,605,400,54),_toggle_settings,true)
		$Buttons/Back.grab_focus()
	else:
		var entries := [
			["Party", "Configure party", configure.emit],
			["Play", "Quick start", play.emit],
			["Expedition", "Expedition Results" if expedition_finished else ("Resume Expedition" if expedition_active else "New Expedition"), expedition.emit],
			["Codex", "Skill Codex" + ("    ·    %d new" % unread if unread else ""), codex.emit],
			["Settings", "Settings & controls", _toggle_settings],
			["Quit", "Quit game", get_tree().quit]
		]
		if can_resume:
			entries[1] = entries[0]
			entries[0] = ["Resume","Resume battle",resume.emit]
		if OS.is_debug_build():
			entries.insert(5, ["Tools", "Tools", _open_tools])
		entries.insert(2, ["Story","Continue Story" if story_active else "New Story",story.emit])
		var spacing := mini(60, 370 / entries.size())
		for i in entries.size():
			var entry: Array = entries[i]
			var item := button($Buttons,entry[0],entry[1],Rect2(92,327+spacing*i,400,spacing-5),entry[2],i==0)
			item.add_theme_font_size_override("font_size",19)
			if (entry[0] == "Story" and story_active) or (entry[0] == "Expedition" and expedition_active):
				item.size.x = 212
				item.add_theme_font_size_override("font_size",17)
				var title := "New " + String(entry[0])
				var fresh := button($Buttons,"New"+entry[0],title,Rect2(312,item.position.y,180,spacing-5),_confirm_new.bind(entry[0]))
				fresh.add_theme_font_size_override("font_size",17)
			if i == 0:
				item.grab_focus()
	$Art.queue_redraw()


func _confirm_new(mode: String) -> void:
	var dialog := ConfirmationDialog.new()
	dialog.title = "New " + mode
	dialog.dialog_text = "Choosing a hero will replace your current story."
	if mode == "Expedition":
		dialog.dialog_text = "Beginning a new expedition will replace your expedition progress and unlocks."
	dialog.ok_button_text = "Continue to setup"
	dialog.confirmed.connect(new_story.emit if mode == "Story" else new_expedition.emit)
	dialog.visibility_changed.connect(func():
		if not dialog.visible:
			dialog.queue_free()
	)
	add_child(dialog)
	dialog.popup_centered()
	dialog.get_cancel_button().grab_focus()


func _open_tools() -> void:
	active_tool = TOOLS.keys().front()
	_buttons()
	enter($Buttons,"tab")
	feedback.play("panel")


func _tool_buttons() -> void:
	var scroll := ScrollContainer.new()
	scroll.name = "ToolScroll"
	scroll.position = Vector2(92,300)
	scroll.size = Vector2(400,304)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	$Buttons.add_child(scroll)
	var list := VBoxContainer.new()
	list.name = "List"
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation",10)
	scroll.add_child(list)
	for key in TOOLS:
		var item := button(list,key,TOOLS[key][0],Rect2(),tool_selected.emit.bind(key))
		item.custom_minimum_size.y = 52
		item.add_theme_font_size_override("font_size",19)
	button($Buttons,"Back","Back to menu",Rect2(92,623,400,52),_close_tools,true)
	var selected := list.get_node(active_tool) as Button
	selected.grab_focus()
	scroll.ensure_control_visible.call_deferred(selected)


func _close_tools() -> void:
	active_tool = ""
	_buttons()
	enter($Buttons,"tab")
	$Buttons/Tools.grab_focus()


func _audio_controls() -> void:
	var panel := Panel.new()
	panel.position = Vector2(545,65)
	panel.size = Vector2(585,358)
	panel.add_theme_stylebox_override("panel",frame(Color("0c172bf5"),EDGE))
	$Buttons.add_child(panel)
	caption(panel,"Audio",Rect2(26,11,510,49),GOLD,28,true)
	var y := 68
	for bus in feedback.DEFAULTS:
		caption(panel,feedback.LABELS.get(bus,bus),Rect2(26,y,193,40),IVORY,18)
		var slider := HSlider.new()
		slider.name = bus
		slider.position = Vector2(226,y+4)
		slider.size = Vector2(255,32)
		slider.add_theme_stylebox_override("slider",frame(Color("16273d"),EDGE,3))
		slider.add_theme_stylebox_override("grabber_area",frame(Color("b58649"),GOLD,3))
		slider.add_theme_stylebox_override("grabber_area_highlight",frame(GOLD,IVORY,3))
		slider.value = feedback.levels[bus]
		panel.add_child(slider)
		var value := caption(panel,"%d%%" % slider.value,Rect2(501,y,66,40),GOLD,16)
		slider.value_changed.connect(func(level):
			feedback.set_level(bus,level)
			value.text = "%d%%" % level)
		y += 46

func _toggle_settings() -> void:
	if settings:
		feedback.flush_settings()
	settings = not settings
	_buttons()
	enter($Buttons,"tab")
	feedback.play("panel" if settings else "back")


func _toggle_speed() -> void:
	speed = 3 - speed
	$Buttons/Speed.text = "Starting speed     %d×" % speed
	speed_changed.emit(speed)


func _unhandled_input(event: InputEvent) -> void:
	if active_tool and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close_tools()
	elif settings and event.is_action_pressed("ui_cancel"):
		_toggle_settings()


func _process(delta: float) -> void:
	time += delta
	for actor in [$Warrior,$Ranger,$Cleric]:
		actor.clock = time * 0.65
		actor.queue_redraw()
	$Art.queue_redraw()


func _paint() -> void:
	var art = $Art
	for x in range(-ceili(art.position.x),900,4):
		var alpha := 0.96 * (1.0 - smoothstep(185.0,865.0,x))
		art.box(x,-art.position.y,4,size.y,Color(0.032,0.054,0.11,alpha))
	for i in 40:
		var p := Vector2(545 + fmod(i*143.7,size.x-545-art.position.x)+sin(time+i)*11,780-fmod(i*32.7+time*13,490.0))
		art.draw_circle(p,1.8,Color(1,0.81,0.46,0.5+0.42*sin(time*2+i)))
	art.diamond(105,116,14,GOLD)
	art.diamond(105,116,9,DEEP)
	art.diamond(105,116,4,GOLD)
	art.label(134,122,"P A R T Y   A U T O B A T T L E R",15,GOLD)
	if active_tool:
		art.label(89,220,"Tools",60,IVORY,true)
		art.label(92,276,"DEVELOPER TOOLS",15,GOLD)
	elif settings:
		art.label(89,220,"Settings",60,IVORY,true)
		art.label(92,298,"PRACTICE BATTLES",15,GOLD)
		for i in 7:
			art.label(94,420+26*i,["Pause or resume","Select hero","Use equipped skill","Cancel aim / main menu","Restart route","DPS meter / battle log","Review the log"][i],16,IVORY)
			art.label(350,420+26*i,["Space","F1 – F3","1 – 5","Esc","R","M","Mouse wheel"][i],16,GOLD,false,142,HORIZONTAL_ALIGNMENT_RIGHT)
	else:
		art.label(87,218,"Hollow",76,IVORY,true)
		art.label(86,296,"Crossing",76,IVORY,true)
		var hint := "Starting a new adventure replaces your current run." if can_resume else "%d fights   ·   Shared XP   ·   Rest at camp every 10 fights." % preload("res://content/progression.tres").length
		art.label(92,706,hint,16,MUTED)
	if save_error:
		art.label(92,755,"Could not save. Changes last for this session.",16,ROSE)
