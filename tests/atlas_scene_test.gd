extends SceneTree

const Atlas = preload("res://expedition/atlas.gd")
const Run = preload("res://expedition/run.gd")
var failed := false

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, reason: String) -> void:
	if not ok:
		printerr("FAIL ",reason)
		failed = true

func run() -> void:
	var game := Run.new()
	game.start(561,32,0,[],"Warrior")
	var atlas := Atlas.new()
	atlas.size = Vector2(960,720)
	atlas.game = game
	atlas.picked.connect(func(id): atlas.selected = id)
	root.add_child(atlas)
	await process_frame
	check(atlas.visibility[2]==2 and atlas._hit(atlas.points[2])==-1,"type-only marker locked")
	check(atlas._hit(atlas.points[32])==-1,"visible boss locked")
	for edge in atlas.trails:
		check(atlas.visibility[edge.from]<=1 and atlas.visibility[edge.to]<=2,"trail ends in revealed territory")
		check(edge.path[0].is_equal_approx(game.world.sites[edge.from].pos),"trail starts on marker")
		check(edge.path[-1].is_equal_approx(game.world.sites[edge.to].pos),"trail ends on marker")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = atlas.points[1]
	atlas._gui_input(click)
	check(atlas.selected==1 and game.phase=="atlas" and game.threat==0,"preview is free")
	atlas.grab_focus()
	var key := InputEventKey.new()
	key.keycode = KEY_RIGHT
	key.pressed = true
	atlas._gui_input(key)
	check(atlas.selected!=1 and game.available(atlas.selected),"keyboard cycles frontier")
	click.button_index = MOUSE_BUTTON_WHEEL_UP
	atlas._gui_input(click)
	check(atlas.terrain.zoom>1,"zoom")
	var drag := InputEventMouseMotion.new()
	drag.relative = Vector2(80,40)
	drag.button_mask = MOUSE_BUTTON_MASK_RIGHT
	var previous := atlas.terrain.focus
	atlas._gui_input(drag)
	check(atlas.terrain.focus!=previous,"pan")
	atlas.center()
	check(atlas.terrain.focus==Vector2.ZERO and atlas.terrain.zoom==1,"recenter")
	var map := game.world
	map.bridges.clear()
	for id in map.sites.size():
		for other in map.sites[id].links:
			if other > id:
				map.trail(id,other)
	check(not map.bridges.is_empty(),"river crossings")
	for bridge in map.bridges:
		var a := bridge[0]
		var b := bridge[1]
		check(sin(a.angle()-map.river_angle(a.length()))*sin(b.angle()-map.river_angle(b.length())) < 0,"opposite banks")
	atlas.queue_free()
	await process_frame
	print("Atlas scene failed = ",failed)
	quit(int(failed))
