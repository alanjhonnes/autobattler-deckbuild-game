extends SceneTree

var failed := false


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		printerr("FAIL ",message)


func _run() -> void:
	var main = preload("res://app/main.tscn").instantiate()
	main.save_path = ""
	root.add_child(main)
	main.screen.get_node("Buttons/Tools").pressed.emit()
	main.screen.get_node("Buttons/ToolScroll/List/CharacterViewer").pressed.emit()
	var viewer = main.screen
	await process_frame
	check(viewer.actors[0].visible and not viewer.actors[1].visible,"Single actor")
	for i in viewer.units.size():
		viewer.unit_pickers[1].select(i+1)
		viewer._select_unit(i+1,1)
		check(viewer.actors[1].weapon == viewer.units[i].equipment,"Default weapon")
		await process_frame
	for i in viewer.levels.size():
		viewer.background.select(i+1)
		viewer._background()
		await process_frame
	var names = viewer.units.map(func(u): return u.title)
	viewer.unit_pickers[1].select(names.find("Ranger")+1)
	viewer._select_unit(0,1)
	viewer.flip[1].button_pressed = true
	viewer.guides.button_pressed = true
	viewer.clip.select(viewer.Clip.ATTACK)
	viewer._clip_changed(2)
	viewer._seek(18)
	check(viewer.actors[1].draw_bow > 0 and viewer.actors[0].swing < 0,"Weapon poses")
	await process_frame
	check(viewer.paused and viewer.frame_time == 18,"Seek pauses")
	if "--capture" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/character-viewer.png")
		check(viewer.actors[0].bounds.has_area(),"Sprite bounds")
	viewer._step(1)
	check(viewer.frame_time == 19,"Frame step")
	viewer.weapon_pickers[0].select(1)
	viewer.clip.select(viewer.Clip.DEFEAT)
	viewer._clip_changed(4)
	viewer.loop.button_pressed = false
	viewer._process(1.0)
	check(viewer.paused and not viewer.actors[0].alive,"Stop at end")
	check(viewer.actors[0].weapon == viewer.weapons[0],"Weapon override")
	viewer.zoom.select(2)
	viewer.clip.select(viewer.Clip.WALK)
	viewer.unit_pickers[1].select(names.find("Hollow Warden")+1)
	viewer._select_unit(0,1)
	viewer._seek(12)
	check(viewer.actors[1].walking,"Walk pose")
	if "--capture" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		var actor = viewer.actors[1]
		check(Rect2(Vector2.ZERO,viewer.stage.size).encloses(actor.transform*actor.bounds),"Warden fits at 2×")
	viewer.closed.emit()
	check(main.screen.has_node("Buttons/ToolScroll/List/CharacterViewer"),"Return to menu")
	await process_frame
	print("Character viewer test complete")
	quit(1 if failed else 0)
