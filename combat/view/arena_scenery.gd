extends Node3D

## Add a repeating span per depth layer. Positive speeds move left on travel.
const Layer = preload("res://combat/view/arena_layer.gd")
const FOREGROUND := 2
const GROUND_TRAVEL := 1280.0
var layers: Array[Node3D] = []
var speeds: Array[float] = []
var horizon_offset := 0.0
# Track the layer carrying ground props so their light effects follow the mesh.
var bank: Node3D
var bank_offset := 0.0
var surfaces: Array[ShaderMaterial] = []
var particle_density := 1.0


func mount() -> void:
	build()
	for child in get_children():
		if child is Layer:
			child.repeat_props()
			if child.foreground:
				mark_foreground(child)
			layers.append(child)
			speeds.append(child.travel_per_fight)


func build() -> void:
	pass


func draw_ambient(_canvas: Node2D, _clock: float) -> void:
	pass


func draw_foreground(_canvas: Node2D, _clock: float) -> void:
	pass


func mark_foreground(span: Node3D) -> void:
	for prop in span.find_children("*","GeometryInstance3D",true,false):
		prop.layers = FOREGROUND


func layer(span: Node3D, speed: float) -> void:
	add_child(span)
	layers.append(span)
	speeds.append(speed)


func scroll(stage: float) -> void:
	for i in layers.size():
		var span := layers[i] as Layer
		var width := span.repeat_width if span else GROUND_TRAVEL
		layers[i].position.x = -fposmod(stage*speeds[i],width)
	horizon_offset = stage*speeds[0] if layers else 0.0
	bank_offset = -bank.position.x if bank else fposmod(stage*GROUND_TRAVEL,GROUND_TRAVEL)


func present(clock: float) -> void:
	for surface in surfaces:
		surface.set_shader_parameter("clock",clock)
