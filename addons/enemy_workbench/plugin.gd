@tool
extends EditorPlugin

const Screen = preload("screen.gd")
var screen: Screen

func _enter_tree() -> void:
	screen = Screen.new()
	screen.open_asset.connect(func(asset): EditorInterface.edit_resource(asset))
	screen.hide()
	screen.saved.connect(_refresh)
	EditorInterface.get_editor_main_screen().add_child(screen)

func _exit_tree() -> void:
	if is_instance_valid(screen): screen.queue_free()

func _has_main_screen() -> bool:
	return true

func _get_plugin_name() -> String:
	return "Enemies"

func _get_plugin_icon() -> Texture2D:
	return EditorInterface.get_editor_theme().get_icon("CharacterBody2D", "EditorIcons")

func _make_visible(show: bool) -> void:
	if screen: screen.visible = show

func _handles(object: Object) -> bool:
	return (object is Screen.VariantFile or (object is CombatantDefinition and not object.primary)) and not object.is_built_in() and screen != null and object.resource_path in screen.records

func _edit(object: Object) -> void:
	if screen and _handles(object):
		screen.select_file(object.resource_path)

func _get_unsaved_status(for_scene := "") -> String:
	if for_scene.is_empty() and screen and screen.dirty():
		return "Enemies has unsaved drafts. Use Review & save in Enemies before leaving."
	return ""

func _refresh(paths: PackedStringArray) -> void:
	for path in paths: EditorInterface.get_resource_filesystem().update_file(path)

