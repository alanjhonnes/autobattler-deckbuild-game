extends SceneTree

var failed := false


func _initialize() -> void:
	_run.call_deferred()


func check(value: bool, reason: String) -> void:
	if not value:
		failed = true
		printerr("FAIL ",reason)


func _run() -> void:
	var main = preload("res://app/main.tscn").instantiate()
	main.save_path = ""
	root.add_child(main)
	main.screen.get_node("Buttons/Tools").pressed.emit()
	main.screen.get_node("Buttons/ToolScroll/List/ArenaViewer").pressed.emit()
	var viewer = main.screen
	await process_frame
	await process_frame
	check(viewer.arena.level.id == &"emerald_steppe","Viewer opens on the default terrain")
	if "--capture" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/arena-viewer.png")
		var path := "res://.godot/arena-capture.png"
		await viewer._capture(path)
		check(Image.load_from_file(path).get_size() == viewer.viewport.size,"PNG excludes toolbars")
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	viewer._camera_input(wheel)
	check(viewer.viewport.canvas_transform.get_scale().x > 1,"Zoom")
	viewer._reset_camera()
	check(viewer.viewport.canvas_transform == Transform2D.IDENTITY,"Reset camera")
	viewer.mode.select(1)
	viewer._restart()
	viewer._process(0.5)
	check(viewer.view.walking and viewer.arena.distance != 0,"Walking preview")
	var distance: float = viewer.arena.distance
	viewer._process(3.0)
	check(is_equal_approx(viewer.arena.distance,distance+viewer.arena.LEG),"Walk loops advance parallax")
	viewer.mode.select(2)
	viewer._restart()
	viewer._process(0.25)
	viewer._pause()
	var tick: int = viewer.battle.state.tick
	check(tick > 0,"Combat advances")
	for i in viewer.levels.size():
		viewer.level_picker.select(i)
		viewer._switch(i)
		viewer._particles(0)
		check(viewer.arena.level != viewer.levels[i],"Particle overrides are local")
		for layer in viewer.layers.get_popup().item_count:
			viewer._toggle_layer(layer)
			viewer._toggle_layer(layer)
		await process_frame
		check(viewer.arena.level.id == viewer.levels[i].id and viewer.battle.state.tick == tick,"Compare paused arenas")
	for i in viewer.RESOLUTIONS.size():
		viewer._resize_preview(i)
		check(viewer.viewport.size.x == viewer.RESOLUTIONS[i].x,"Preview width")
	viewer.closed.emit()
	check(main.screen.has_node("Buttons/ToolScroll/List/ArenaViewer"),"Return to menu")
	await process_frame
	print("Arena viewer test complete")
	quit(1 if failed else 0)
