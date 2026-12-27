extends SceneTree

var failed := false


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, title: String) -> void:
	if not ok:
		failed = true
		printerr("FAIL ",title)


func capture(title: String) -> void:
	if "--capture" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/ai-"+title+".png")


func _run() -> void:
	var main = preload("res://app/main.tscn").instantiate()
	main.save_path = ""
	root.add_child(main)
	main.screen.get_node("Buttons/Tools").pressed.emit()
	main.screen.get_node("Buttons/ToolScroll/List/AIInspector").pressed.emit()
	var editor = main.screen
	var panel = editor.battle
	await process_frame
	check(panel.scene.paused and panel.state.tick == 0,"Paused opening")
	check(panel.snapshot.pick == 1 and panel.snapshot.rows[0].note == "Insufficient adrenaline","Fallback reason")
	panel.scene.orders.select_hero(2)
	check(panel.selected == 2 and panel.snapshot.rows[0].note.contains("HP"),"Selection follows the command bar and shows unmet rules")
	panel._select(0)
	await capture("opening")
	panel._step()
	check(panel.state.tick == 1 and panel.scene.paused,"One tick")
	panel._select(2)
	panel._history(true)
	check(panel.snapshot.tick == 1 and panel.snapshot.pick >= 0,"Cleric snapshot")
	await capture("choice")
	panel._select(3)
	check(panel.state.units[3].hostile,"Enemy inspection")
	var normal := BattleSimulation.new(editor.setup.snapshot(),PriorityAI.new())
	editor.setup.apply(normal.state)
	for i in 180: normal.step()
	for i in 179: panel._step()
	check(panel.scene.battle.events.size() == normal.events.size(),"Same event count")
	for i in normal.events.size():
		check(normal.events[i].values() == panel.scene.battle.events[i].values(),"Identical event %d" % i)
	panel.scene.restart()
	await process_frame
	panel._select(1)
	panel.stop.button_pressed = true
	panel.scene._pause()
	panel._process(0.15)
	check(panel.state.tick == 1 and panel.history and panel.scene.paused,"Stop on the selected AI choice")
	panel._select(0)
	panel._toggle_ai()
	panel._step()
	check(panel.policy.manual.has(0),"Manual mode")
	panel.scene.restart()
	await process_frame
	panel._select(3)
	panel._toggle_ai()
	panel._step()
	check(not panel.state.units[3].action and not panel.policy.last.has(3),"Manual enemy holds")
	panel._queue()
	check(panel.state.units[3].pending != null,"Enemy order queued")
	panel._step()
	check(panel.state.units[3].action != null,"Enemy order started")
	panel.scene.edit_party.emit()
	check(editor.editor.visible,"Back to shared setup")
	for i in 6: editor._add(0)
	editor._change_enemies(3)
	editor._select(0,8)
	editor.inspect_ai.pressed.emit()
	panel = editor.battle
	check(panel.picker.item_count == 18 and panel.selected == 8,"Inspect configured 9v9")
	panel.scene._focus(17)
	panel._refresh()
	check(panel.snapshot.rows[panel.snapshot.pick].target == 17,"Party focus wins ranking")
	panel._step()
	panel._history(true)
	panel.scene._focus(12)
	panel._refresh()
	check(panel.snapshot.focus == 17 and panel.snapshot.rows[panel.snapshot.pick].target == 17,"Recorded decision keeps previous focus")
	await capture("full")
	panel.scene.get_node("Controls/Menu").pressed.emit()
	check(main.screen.has_node("Buttons/ToolScroll/List/AIInspector"),"Return to Tools")
	await process_frame
	print("AI inspector checks complete. Failed = ",failed)
	quit(1 if failed else 0)
