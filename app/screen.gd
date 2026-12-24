extends "res://combat/view/ink.gd"

const DEEP := Color("10192a")
const PANEL := Color("152136")
const EDGE := Color("344661")


func frame(fill: Color, border: Color, radius := 5) -> StyleBoxFlat:
	var bg := StyleBoxFlat.new()
	bg.bg_color = fill
	bg.border_color = border
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(radius)
	return bg


func button(parent: Node, key: String, title: String, bounds: Rect2, action: Callable, primary := false) -> Button:
	var item := Button.new()
	item.name = key
	item.text = title
	item.position = bounds.position
	item.size = bounds.size
	item.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	item.add_theme_font_size_override("font_size", 16)
	style(item, primary)
	item.pressed.connect(action)
	parent.add_child(item)
	return item


func style(item: Button, primary := false, selected := false) -> void:
	for mode in ["normal","hover","pressed","disabled","focus"]:
		var lit: bool = mode in ["hover","pressed"]
		var fill := Color("2a4058") if lit else Color("18253be8")
		if primary:
			fill = Color("ffdb97") if lit else GOLD
		elif selected:
			fill = Color("31445b") if lit else Color("25374c")
		var rim := GOLD if selected or lit or primary else EDGE
		if mode == "focus":
			fill = Color.TRANSPARENT
			rim = IVORY
		item.add_theme_stylebox_override(mode,frame(fill,rim))
		var tint := DEEP if primary else IVORY
		if mode == "disabled":
			tint = MUTED
		item.add_theme_color_override("font_" + ("" if mode=="normal" else mode+"_") + "color",tint)


func caption(parent: Node, text: String, bounds: Rect2, color: Color, px := 15, fancy := false) -> Label:
	var line := Label.new()
	line.text = text
	line.position = bounds.position
	line.size = bounds.size
	line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	line.mouse_filter = MOUSE_FILTER_IGNORE
	line.add_theme_font_size_override("font_size",px)
	line.add_theme_color_override("font_color",color)
	if fancy:
		line.add_theme_font_override("font",serif)
	parent.add_child(line)
	return line


# A uniform type and icon scale keeps the panels sharp. Screens can spend
# the remaining width on longer rows and the remaining height on more rows.
func fit_screen(design_height: float, minimum_width: float) -> void:
	var bounds := get_viewport_rect().size
	var factor := minf(bounds.y/design_height,bounds.x/minimum_width)
	scale = Vector2.ONE*factor
	size = bounds/factor
	queue_redraw()
