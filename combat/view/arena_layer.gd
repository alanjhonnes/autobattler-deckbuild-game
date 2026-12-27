extends Node3D

## Place props beneath this node within one repeating span.
@export var travel_per_fight := 1280.0
## Use a longer span for landmarks that should only appear once on ultrawide displays.
@export_range(1280,4096) var repeat_width := 1280.0
@export var foreground := false


func repeat_props() -> void:
	var originals := get_children()
	for offset in [-repeat_width,repeat_width,2.*repeat_width]:
		for prop in originals:
			if prop is Node3D:
				var copy := prop.duplicate() as Node3D
				copy.position.x += offset
				add_child(copy)
