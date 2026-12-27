extends SceneTree

var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ",message)


func run() -> void:
	var main = preload("res://app/main.tscn").instantiate()
	main.save_path = ""
	root.add_child(main)
	var sound = root.get_node("Feedback")
	var levels = sound.levels.duplicate()
	main.screen.get_node("Buttons/Tools").pressed.emit()
	main.screen.get_node("Buttons/ToolScroll/List/AudioLab").pressed.emit()
	var lab = main.screen
	check(sound.previewing and not sound.score and not sound.environment,"Menu silenced")
	check(lab.keys.size() == sound.streams.size(),"Complete library")
	for key in sound.streams:
		check(lab.keys.has(key),"Missing "+key)
	lab.keys.crossing.pressed.emit()
	lab.keys.forest.pressed.emit()
	lab.keys.charge.pressed.emit()
	var music = lab.rows[0]
	var fx = lab.rows[2]
	check(fx.player.stream.loop_mode == AudioStreamWAV.LOOP_DISABLED and sound.streams.charge.loop_mode == AudioStreamWAV.LOOP_FORWARD,"Independent loop")
	check(fx.player.bus == &"Combat" and lab.rows[1].player.bus == &"Ambience","Routing")
	await create_timer(.35).timeout
	check(music.player.playing and music.player.get_playback_position() > 0,"Music advances")
	music.play.pressed.emit()
	check(music.player.stream_paused,"Pause")
	music.play.pressed.emit()
	music.seek.value = music.seek.max_value*.5
	music.volume.value = 35
	lab.keys.blade.pressed.emit()
	check(music.player.playing and lab.rows[1].player.playing,"Independent layers")
	await create_timer(.2).timeout
	check(music.player.get_playback_position() >= music.seek.max_value*.45,"Seek")
	if "--capture" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/audio-lab.png")
	lab._stop_all()
	for row in lab.rows:
		check(not row.player.playing,"Stop all")
	lab._close()
	check(main.screen.active_tool == "AudioLab","Return to Tools")
	check(not sound.previewing and sound.score == "crossing" and sound.environment == "night","Menu restored")
	check(sound.levels == levels,"Preserve settings")
	await create_timer(.2).timeout
	print("Audio Lab failures: ",failures)
	quit(1 if failures else 0)
