extends SceneTree

## Run the normal Lab in game mode, with one detached workbench snapshot.
func _initialize() -> void:
	_start.call_deferred()

func _start() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or not args[0].match("res://.godot/vfx-preview-*.tres") or args[0].get_base_dir() != "res://.godot":
		quit(1)
		return
	var skill := ResourceLoader.load(args[0],"",ResourceLoader.CACHE_MODE_IGNORE) as SkillDefinition
	if not skill or skill.validate():
		push_error("Invalid VFX Lab snapshot")
		quit(1)
		return
	DirAccess.remove_absolute(args[0])
	var lab := preload("res://app/dev/vfx_lab.gd").new()
	lab.draft = skill
	lab.closed.connect(quit)
	root.title = "VFX Lab   ·   Draft   /   " + skill.title
	root.add_child(lab)
