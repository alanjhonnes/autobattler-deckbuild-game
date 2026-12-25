extends Resource

## Shared templates. All mutable shader state belongs to a mounted stage.
@export var id: StringName
@export var scenery: PackedScene
@export var sky: Shader
@export var ground: Shader
## World Z where the floor starts covering distant scenery.
@export var ground_back_z := -750.0
@export var lens: Shader
@export var sky_speed := 6.0
@export var reflections := false
@export_range(0,128) var fireflies := 32
@export var firefly_tint := Color.TRANSPARENT
@export_range(0,128) var pollen := 0
@export var ember_sources := PackedFloat32Array()
