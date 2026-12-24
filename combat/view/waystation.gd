extends "res://combat/view/arena_scenery.gd"


func build() -> void:
	var builder := preload("res://combat/view/waystation_scenery.gd").new()
	var shore := builder.build_shore()
	shore.position.z = -174
	layer(shore,160)
	var quay := builder.build_quay()
	quay.position.z = -273
	layer(quay,1280)
	var near := builder.build_foreground()
	near.position.z = 342
	mark_foreground(near)
	layer(near,1280)
	surfaces.append(builder.material)
