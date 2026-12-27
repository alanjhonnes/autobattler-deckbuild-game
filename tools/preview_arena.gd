extends SceneTree

## Example: --script tools/preview_arena.gd -- forest bombardier walk
func _initialize() -> void:
	_start.call_deferred()


func _start() -> void:
	var args := OS.get_cmdline_user_args()
	var level := args[0] if args else String(preload("res://combat/view/arena.gd").DEFAULT.id)
	var fight := args[1] if args.size() > 1 else "mark_and_execute"
	var path := "res://content/arenas/%s.tres" % level
	var encounter := "res://content/encounters/%s.tres" % fight
	if not ResourceLoader.exists(path) or not ResourceLoader.exists(encounter):
		printerr("Unknown arena or encounter: ",level," / ",fight)
		quit(1)
		return
	var scene = preload("res://app/battle.tscn").instantiate()
	scene.preview_arena = load(path)
	scene.encounter = load(encounter)
	scene.open_menu.connect(quit)
	scene.edit_party.connect(quit)
	root.add_child(scene)
	if "walk" in args:
		scene.walk_left = scene.WALK_SECONDS
		scene.get_node("BattleView").travel(0)
	elif "still" in args:
		scene._pause()
