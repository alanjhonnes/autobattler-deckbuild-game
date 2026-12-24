@tool
extends "res://combat/view/prop_marker.gd"

## Select the warm variety for the entire cluster, including its light.
@export var amber := false

const SPAN := 1280.
var cap: Vector3
var bank: Node3D
var lamp: OmniLight3D
var repeat: OmniLight3D


func tint() -> Color:
	return Color("ffad42") if amber else Color("20efff")


func illuminate(layer: Node3D) -> void:
	bank = layer
	lamp = OmniLight3D.new()
	lamp.light_color = tint()
	lamp.omni_attenuation = 0.
	lamp.omni_range = 8.*radius+28
	repeat = lamp.duplicate()
	add_child(lamp)
	add_child(repeat)


func present(clock: float, margin := 0.) -> void:
	var x := fposmod(cap.x+bank.position.x,SPAN)
	lamp.position = Vector3(x,cap.y-radius*.34,cap.z+bank.position.z+4)-position
	lamp.light_energy = .71+.15*sin(clock*1.46+cap.x*.019)
	# Only the part of a light pool that crosses a seam needs another light.
	repeat.visible = minf(x,SPAN-x)<lamp.omni_range+margin
	if repeat.visible:
		repeat.position = lamp.position+Vector3.RIGHT*(SPAN if x<SPAN*.5 else -SPAN)
		repeat.light_energy = lamp.light_energy


func scatter(canvas: Node2D, camera: Camera3D, clock: float) -> void:
	var pixels := camera.get_viewport().get_visible_rect().size
	var margin := (pixels.x*camera.size/pixels.y-SPAN)*.5
	var p := (camera.unproject_position(cap+Vector3.BACK*bank.position.z)-pixels*.5)*camera.size/pixels.y+Vector2(640,280)
	p.x = fposmod(p.x+bank.position.x,SPAN)
	p.y += 76
	var size := lamp.omni_range*.55
	var flicker := .236+.035*sin(clock*1.46+cap.x*.019)
	for x in [p.x,p.x-SPAN if p.x>640 else p.x+SPAN]:
		if x < -size*1.23-margin or x > SPAN+size*1.23+margin:
			continue
		var center := Vector2(x,p.y)
		canvas.glow(center,size*1.23,tint(),flicker,.86)
		for j in 5:
			var t := fposmod(clock*(.22+.026*j)+cap.x*.51+j*.413,1)
			var offset := Vector2(sin(j*7.4+cap.x+t*2.)*.47,-t*.75)*size
			var bright := .86*sin(t*PI)
			canvas.glow(center+offset,7,tint(),bright*.54)
			canvas.glow(center+offset,2.3,tint().lightened(.66),bright)
