extends "res://app/screen.gd"

signal closed

const Sound = preload("res://app/audio/feedback_audio.gd")
@onready var sound: Sound = get_node("/root/Feedback")
var panel := Control.new()
var keys := {}
var rows: Array[Channel] = []
var active := true

class Channel:
	var player := AudioStreamPlayer.new()
	var key := ""
	var gain := 0.0
	var title: Label
	var time: Label
	var play: Button
	var loop: Button
	var seek := HSlider.new()
	var dragging := false
	var volume := HSlider.new()


func _ready() -> void:
	sound.begin_preview()
	add_child(panel)
	get_viewport().size_changed.connect(_layout)
	_layout()
	button(panel,"Back","‹  Tools",Rect2(24,18,100,40),_close)
	caption(panel,"Audio Lab",Rect2(148,14,220,46),GOLD,30,true)
	caption(panel,"Choose a clip to play it. Music, ambience and effects can play together.",Rect2(352,18,750,40),MUTED,16)
	button(panel,"StopAll","Stop all",Rect2(1116,18,140,40),_stop_all,true)
	_channel("Music",80,true)
	_channel("Ambience",210,true)
	_channel("Sound effects",340,false)
	_buttons(rows[0],Sound.SCORES,80)
	_buttons(rows[1],Sound.ENVIRONMENTS,210)
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(32,470)
	scroll.size = Vector2(1216,258)
	scroll.follow_focus = true
	panel.add_child(scroll)
	var library := Control.new()
	scroll.add_child(library)
	var y := 0
	for bus in ["Combat","Interface","Rewards"]:
		var clips := Sound.CUES.keys().filter(func(key): return Sound.CUES[key][0] == bus)
		if bus == "Combat":
			clips = clips.filter(func(key): return not sound.takes.has(key))
			clips.append("charge")
			for family in Sound.FAMILIES:
				clips.append_array(sound.takes[family])
		caption(library,bus,Rect2(8,y,148,40),GOLD,18)
		_buttons(rows[2],clips,y,library)
		y += ceili(clips.size()/6.0)*46+14
	library.custom_minimum_size = Vector2(1190,y)
	caption(panel,"Preview levels reset on exit. Game volume settings and muted channels still apply.",Rect2(40,750,1150,32),MUTED)


func _layout() -> void:
	fit_screen(800,1280)
	panel.position = (size-Vector2(1280,800))/2


func _draw() -> void:
	box(0,0,size.x,size.y,DEEP)
	for y in [70,200,330,460]:
		draw_style_box(frame(PANEL,EDGE,8),Rect2(panel.position+Vector2(24,y),Vector2(1232,278 if y==460 else 120)))


func _buttons(row: Channel, clips: Array, y: int, parent: Control = null) -> void:
	var target := parent if parent else panel
	if row == rows[0]:
		var scores := HBoxContainer.new()
		scores.position = Vector2(190,y)
		scores.size = Vector2(1048,40)
		scores.add_theme_constant_override("separation",6)
		panel.add_child(scores)
		target = scores
	var columns := 6 if parent else maxi(8,clips.size())
	var width := 172 if parent else floori(1056.0/columns)
	var left := 158 if parent else 190
	for i in clips.size():
		var key: String = clips[i]
		var rect := Rect2(left+(i%columns)*width,y+floori(float(i)/columns)*46,width-8,40)
		var item := button(target,key,"XP" if key=="xp" else key.capitalize(),rect,_choose.bind(row,key))
		if target is HBoxContainer:
			item.add_theme_font_size_override("font_size",14)
			item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		item.tooltip_text = "%s.wav   ·   %.2f s" % [key,sound.streams[key].get_length()]
		keys[key] = item


func _channel(title: String, y: int, looping: bool) -> void:
	var row := Channel.new()
	rows.append(row)
	panel.add_child(row.player)
	caption(panel,title,Rect2(40,y,150,40),GOLD,19,true)
	if not looping:
		caption(panel,"Select a sound below to preview it over the current mix.",Rect2(190,y,800,40),MUTED,16)
	y += 51
	row.title = caption(panel,"No clip",Rect2(40,y,150,38),IVORY,16)
	row.play = button(panel,title+"Play","Play",Rect2(190,y,92,38),_play.bind(row))
	row.play.disabled = true
	button(panel,title+"Stop","Stop",Rect2(290,y,80,38),_stop.bind(row))
	row.loop = button(panel,title+"Loop","Loop",Rect2(378,y,96,38),_loop.bind(row))
	row.loop.toggle_mode = true
	row.loop.button_pressed = looping
	_loop(row)
	row.seek.position = Vector2(494,y+6)
	row.seek.size = Vector2(274,26)
	row.seek.step = .001
	row.seek.editable = false
	panel.add_child(row.seek)
	row.seek.value_changed.connect(_seek.bind(row))
	row.seek.drag_started.connect(func(): row.dragging = true)
	row.seek.drag_ended.connect(func(_changed): row.dragging = false)
	row.time = caption(panel,"—",Rect2(782,y,175,38),MUTED)
	caption(panel,"Level",Rect2(958,y,60,38),MUTED)
	row.volume.position = Vector2(1012,y+6)
	row.volume.size = Vector2(158,26)
	row.volume.value = 100
	panel.add_child(row.volume)
	var percent := caption(panel,"100%",Rect2(1184,y,70,38),IVORY)
	row.volume.value_changed.connect(func(value: float):
		percent.text = "%d%%" % value
		_gain(row))
	row.player.finished.connect(_stop.bind(row))


func _choose(row: Channel, key: String) -> void:
	_stop(row)
	if row.key:
		style(keys[row.key])
	row.key = key
	style(keys[key],false,true)
	row.title.text = keys[key].text
	var cue: Array = Sound.CUES.get(sound.take_cues.get(key,key),["Combat",-17])
	if key in Sound.SCORES:
		cue = ["Music",-12 if key=="crossing" else -10]
	elif key in Sound.ENVIRONMENTS:
		cue = ["Ambience",-20]
	row.player.bus = cue[0]
	row.gain = cue[1]
	_gain(row)
	# Loop changes must never modify the shared gameplay stream.
	row.player.stream = sound.streams[key].duplicate()
	row.seek.max_value = row.player.stream.get_length()
	row.seek.editable = true
	row.play.disabled = false
	_loop(row)
	_play(row)


func _gain(row: Channel) -> void:
	row.player.volume_linear = db_to_linear(row.gain)*row.volume.value/100.0


func _loop(row: Channel) -> void:
	var enabled := row.loop.button_pressed
	style(row.loop,false,enabled)
	row.loop.text = "Loop ✓" if enabled else "Loop"
	var clip := row.player.stream as AudioStreamWAV
	if clip:
		clip.loop_end = roundi(clip.get_length()*clip.mix_rate)
		clip.loop_mode = AudioStreamWAV.LOOP_FORWARD if enabled else AudioStreamWAV.LOOP_DISABLED


func _play(row: Channel) -> void:
	if row.player.stream_paused:
		row.player.stream_paused = false
	elif row.player.playing:
		row.player.stream_paused = true
	else:
		row.player.play(row.seek.value)
	row.play.text = "Play" if row.player.stream_paused else "Pause"


func _seek(value: float, row: Channel) -> void:
	if row.player.playing or row.player.stream_paused:
		row.player.seek(value)


func _stop(row: Channel) -> void:
	row.player.stop()
	row.player.stream_paused = false
	row.seek.set_value_no_signal(0)
	row.play.text = "Play"


func _stop_all() -> void:
	for row in rows:
		_stop(row)


func _process(_delta: float) -> void:
	for row in rows:
		if not row.key:
			continue
		if row.player.playing and not row.player.stream_paused and not row.dragging:
			row.seek.set_value_no_signal(row.player.get_playback_position())
		row.time.text = "%.2f / %.2f s" % [row.seek.value,row.seek.max_value]


func _close() -> void:
	if active:
		_release()
		closed.emit()


func _release() -> void:
	active = false
	_stop_all()
	sound.previewing = false


func _exit_tree() -> void:
	if active:
		_release()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()
