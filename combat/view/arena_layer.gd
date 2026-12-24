extends Node3D

## Place props beneath this node in the editor, within one 1280-unit span.
@export var travel_per_fight := 1280.0
@export var foreground := false


func repeat_props() -> void:
	var originals := get_children()
	for offset in [-1280,1280,2560]:
		for prop in originals:
			if prop is Node3D:
				var copy := prop.duplicate() as Node3D
				copy.position.x += offset
				add_child(copy)
