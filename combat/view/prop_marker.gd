@tool
extends Marker3D

@export_range(1,256) var radius := 24.0:
	set(value):
		radius = value
		gizmo_extents = radius
