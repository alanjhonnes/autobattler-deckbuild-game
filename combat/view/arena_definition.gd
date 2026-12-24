extends Resource

## Shared templates. All mutable shader state belongs to a mounted stage.
@export var id: StringName
@export var scenery: PackedScene
@export var sky: Shader
@export var ground: Shader
@export var lens: Shader
@export var sky_speed := 72.0
@export var reflections := false
@export_range(0,128) var fireflies := 32
@export var firefly_tint := Color.TRANSPARENT
@export_range(0,128) var pollen := 0
@export var ember_sources := PackedFloat32Array()
