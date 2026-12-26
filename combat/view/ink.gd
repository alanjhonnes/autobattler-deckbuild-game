extends Control

const UnitStats = preload("res://party/unit_stats.gd")
const IVORY := Color("f2ead8")
const MUTED := Color("9caec4")
const GOLD := Color("efc37b")
const MINT := Color("73ddc6")
const BLUE := Color("72bdff")
const PURPLE := Color("d3a2fa")
const ROSE := Color("ff9397")
const LINE := Color("303c51")
var serif := SystemFont.new()


func _init() -> void:
	serif.font_names = PackedStringArray(["Georgia", "Liberation Serif", "Times New Roman"])
	serif.font_weight = 700


func label(x: float, baseline: float, value: String, px: int, color: Color, fancy := false, width := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(serif if fancy else ThemeDB.fallback_font, Vector2(x,baseline),value,align,width,px,color)


func box(x: float, y: float, w: float, h: float, color: Color) -> void:
	draw_rect(Rect2(x,y,w,h),color)


func diamond(x: float, y: float, r: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([Vector2(x,y-r), Vector2(x+r,y), Vector2(x,y+r), Vector2(x-r,y)]),color)
