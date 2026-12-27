extends Button

## Route recaps use battle time. Standalone results advance in real time.
var duration := 0.0
var remaining := 0.0
var hovering := false

func _ready() -> void:
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mouse_entered.connect(_hover.bind(true))
	mouse_exited.connect(_hover.bind(false))
	set_process(false)
	add_theme_font_size_override("font_size",17)
	for mode in ["normal","hover","pressed","disabled"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("28425e") if mode == "hover" else Color("14253b")
		style.set_corner_radius_all(6)
		style.set_border_width_all(1)
		style.border_color = Color("efc37b") if mode == "hover" else Color("526883")
		style.content_margin_bottom = 7
		add_theme_stylebox_override(mode,style)

func start(seconds: float, automatic := false) -> void:
	duration = seconds
	remaining = seconds
	show()
	hovering = is_hovered()
	set_process(automatic)
	queue_redraw()

func _hover(value: bool) -> void:
	hovering = value
	queue_redraw()

func advance(delta: float) -> float:
	if hovering or disabled:
		return 0.0
	var elapsed := minf(remaining,delta)
	remaining -= elapsed
	queue_redraw()
	return elapsed

func _process(delta: float) -> void:
	advance(delta)
	if remaining == 0.0:
		set_process(false)
		pressed.emit()

func _draw() -> void:
	if duration <= 0.0:
		return
	var track := Rect2(5,size.y-7,size.x-10,4)
	draw_rect(track,Color("081223"))
	track.size.x *= 1.0-remaining/duration
	draw_rect(track,Color("73ddc6") if hovering else Color("efc37b"))
