extends "res://combat/view/arena_scenery.gd"


func build() -> void:
	var builder := preload("res://combat/view/waystation_scenery.gd").new()
	var shore := builder.build_shore()
	shore.position.z = -174
	layer(shore,16)
	var pines := builder.build_pines()
	# Keep the whole rocky bank between the waterline and the back of the
	# quay. Even the widest boulders must clear the pillars as they pass.
	pines.position.z = -124
	layer(pines,64)
	bank = builder.build_quay()
	bank.position.z = -273
	layer(bank,GROUND_TRAVEL)
	var near := builder.build_foreground()
	near.position.z = 342
	mark_foreground(near)
	layer(near,1664)
	surfaces.append(builder.material)
