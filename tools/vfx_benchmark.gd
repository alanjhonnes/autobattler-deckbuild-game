extends SceneTree

const Cases = preload("res://app/dev/vfx_scenarios.gd")
var scene
var field
var view
var args := {}
var cases := Cases.new()
var stage: SubViewport

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		var pair := arg.split("=",true,1)
		if pair.size() == 2: args[pair[0]] = pair[1]
	run.call_deferred()

func run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	scene = load("res://app/battle.tscn").instantiate()
	root.add_child(scene)
	scene.set_process(false)
	view = scene.get_node("BattleView")
	field = view.get_node("Field")
	stage = view.get_node("Arena/Stage")
	RenderingServer.viewport_set_measure_render_time(stage.get_viewport_rid(),true)
	print("VFX ",root.size," ",RenderingServer.get_video_adapter_name()," ",args)
	for arena in String(args.get("arenas","waystation,forest")).split(","):
		scene.preview_arena = load("res://content/arenas/"+arena+".tres")
		for name in String(args.get("cases","idle,standard,fireball,storm,lights,maximum,recovery,restart")).split(","):
			var index: int = Cases.Case[name.to_upper()]
			scene.encounter = cases.build(index)
			scene.policy = cases.policy()
			for run_id in int(args.get("runs",3)):
				await sample(arena,name,run_id)
	view.feedback.begin_preview()
	view.charge_player.stop()
	scene.queue_free()
	await process_frame
	await create_timer(.12).timeout
	quit()

func restart() -> void:
	scene.restart()
	cases.prepare(scene.battle.state)
	var off := String(args.get("off","")).split(",")
	field.light_strength = 0.0 if "lights" in off or "combat" in off else 1.0
	if field.has_method("set_layers"): field.set_layers(off)
	for card in view.cards:
		card.show_numbers = "numbers" not in off
	view.get_node("Units").visible = "overlays" not in off

func sample(arena: String, name: String, run_id: int) -> void:
	var start := Time.get_ticks_usec()
	restart()
	var mount := (Time.get_ticks_usec()-start)*0.001
	var samples := PackedFloat64Array()
	var cpu := PackedFloat64Array()
	var gpu := PackedFloat64Array()
	var calls := PackedInt32Array()
	var peak := Vector4i.ZERO
	var count := int(args.get("frames",120))
	for i in count+20:
		var tick := Time.get_ticks_usec()
		if name == "restart" and i%10 == 0: restart()
		scene._process(1.0/60.0)
		var prep := Time.get_ticks_usec()-tick
		await process_frame
		await RenderingServer.frame_post_draw
		if i < 20: continue
		samples.append((Time.get_ticks_usec()-tick)*0.001)
		cpu.append(prep*0.001)
		gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(stage.get_viewport_rid()))
		calls.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		peak = peak.max(Vector4i(field.charges.size(),field.shots.size(),field.pulses.size(),field.lit))
		if args.has("capture") and run_id == 0 and i+1 in [66,79,103]:
			root.get_texture().get_image().save_png("res://.godot/%s-%s-%s-%d.png" % [args.capture,arena,name,i+1])
	samples.sort()
	cpu.sort()
	gpu.sort()
	calls.sort()
	var p := floori(count*0.95)
	print("SAMPLE ",JSON.stringify({"arena":arena,"case":name,"run":run_id,"mount":mount,
		"p50":samples[count/2],"p95":samples[p],"p99":samples[floori(count*0.99)],
		"cpu95":cpu[p],"stage_gpu95":gpu[p],"calls95":calls[p],"memory":OS.get_static_memory_usage(),
		"peak":str(peak),"stats":field.diagnostics() if field.has_method("diagnostics") else {}}))
