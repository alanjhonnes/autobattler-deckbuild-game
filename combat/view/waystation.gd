extends "res://combat/view/arena_scenery.gd"


func build() -> void:
	var builder := preload("res://combat/view/waystation_scenery.gd").new()
	layer(builder.build_shore(),160)
	layer(builder.build_quay(),1280)
	var near := builder.build_foreground()
	mark_foreground(near)
	layer(near,1280)
	surfaces.append(builder.material)
