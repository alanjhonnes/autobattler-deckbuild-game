## A hover preview can be temporarily locked or promoted to a movable snapshot.
extends CanvasLayer

signal pinned(info: Dictionary)

const Icon = preload("res://party/skill_icon.gd")
const Content = preload("res://app/tooltip_content.gd")
const GOLD = Color("efc579")
const WHITE = Color("f8edd6")
const MINT = Color("89dfce")
const BLUE = Color("94ccff")
const DIM = Color("b3c6cf")
const WIDTH = 452
const MARGIN = 12
var preview: PanelContainer
var source: Control
var source_rect: Rect2
var suppressed: Control
const REST = "Alt to lock   ·   Alt+P or drag to pin"
const LOCK = "Locked    ·    Pin or drag to keep"
var held := false
var moving: PanelContainer
var offset_in_card: Vector2
var pointer := Vector2.ZERO
var hovering := 0.0
var away := 0.0
var keyboard := false
var shown: Dictionary = {}
var serif := SystemFont.new()


func _ready():
	layer = 9
	serif.font_names = PackedStringArray(["Georgia","DejaVu Serif","Times New Roman"])
	get_viewport().size_changed.connect(_fit_all)
	get_parent().visibility_changed.connect(_visibility_changed)



func _visibility_changed() -> void:
	if not get_parent().is_visible_in_tree():
		reset()


static func bind(node: Control, data: Dictionary) -> void:
	node.set_meta("inspect",data)


static func hint(node: Control, title: String, body := "") -> void:
	bind(node,{"kind":"Control","title":title,"body":body})



func reset() -> void:
	_dismiss()
	suppressed = null
	held = false
	moving = null
	keyboard = false
	for card in get_children():
		remove_child(card)
		card.queue_free()



func _dismiss():
	if is_instance_valid(preview):
		remove_child(preview)
		preview.queue_free()
	shown = {}
	preview = null
	source = null
	hovering = 0
	away = 0


func _fit_all():
	for card in get_children(): _fit_card(card)


func _fit_card(card: Control):
	if card != preview or not is_instance_valid(source):
		_place(card,card.position)
		return
	# Keep the whole row clear, including when Alt expands the glossary.
	var rect := source.get_global_rect()
	source_rect = rect
	var x := rect.get_center().x - card.size.x * 0.5
	var above := rect.position.y - MARGIN * 2
	var below := get_viewport().get_visible_rect().size.y - rect.end.y - MARGIN * 2
	var y := rect.position.y - MARGIN - card.size.y
	if shown.get("side",false) or card.size.y > maxf(above,below):
		var fits_right := rect.end.x + card.size.x + MARGIN * 2 <= get_viewport().get_visible_rect().size.x
		x = rect.end.x + MARGIN if fits_right else rect.position.x - card.size.x - MARGIN
		y = rect.get_center().y - card.size.y * 0.5
	elif card.size.y > above and below > above:
		y = rect.end.y + MARGIN
	# Prefer a clear space beside the source when comparing multiple snapshots.
	var preferred := Vector2(x,y)
	if get_child_count() > 1:
		var centered := rect.get_center() - card.size * 0.5
		var choices := [preferred,
			Vector2(centered.x,rect.end.y + MARGIN),
			Vector2(centered.x,rect.position.y - MARGIN - card.size.y),
			Vector2(rect.end.x + MARGIN,centered.y),
			Vector2(rect.position.x - MARGIN - card.size.x,centered.y)]
		for point in choices:
			_place(card,point)
			var bounds := card.get_global_rect().grow(4)
			if bounds.intersects(rect):
				continue
			var clear := true
			for other in get_children():
				if other != card and bounds.intersects(other.get_global_rect()):
					clear = false
					break
			if clear:
				return
	_place(card,preferred)


func _place(card: Control, point: Vector2):
	var room := get_viewport().get_visible_rect().size - card.size - Vector2.ONE*MARGIN
	card.position = point.min(room).max(Vector2.ONE*MARGIN).round()


func _notification(what):
	if what == NOTIFICATION_PAUSED: hide()
	if what == NOTIFICATION_UNPAUSED: show()
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_PAUSED]:
		held = false
		moving = null
		_dismiss()


func _input(event):
	if event is InputEventMouse:
		keyboard = false
		if not preview and pointer.distance_to(event.position) > 5: hovering = 0
		pointer = event.position
	if event is InputEventKey and not event.echo:
		if event.keycode in [KEY_TAB,KEY_LEFT,KEY_UP,KEY_RIGHT,KEY_DOWN]:
			keyboard = true
		if event.keycode==KEY_ALT or event.physical_keycode==KEY_ALT:
			held = event.pressed
			if held: suppressed = null
			if preview:
				preview.get_node("%Hint").text = LOCK if held else REST
				preview.get_node("%Glossary").visible = held and not preview.get_node("%Glossary").text.is_empty()
		if event.keycode == KEY_P and held and event.pressed and preview:
			_pin(preview)
			get_viewport().set_input_as_handled()
		if event.keycode==KEY_ESCAPE and event.pressed and get_child_count():
			var top = get_child(-1)
			if top == preview:
				suppressed = source
				_dismiss()
			else: top.queue_free()
			moving = null
			get_viewport().set_input_as_handled()
	if is_instance_valid(moving):
		if event is InputEventMouseMotion:
			_place(moving,event.position-offset_in_card)
			get_viewport().set_input_as_handled()
		elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
			moving = null
			get_viewport().set_input_as_handled()


func _process(delta):
	var viewport := get_viewport()
	if viewport.gui_is_dragging():
		_dismiss()
		return
	if not get_parent().is_visible_in_tree():
		return
	if preview and (not is_instance_valid(source) or not source.is_visible_in_tree()):
		_dismiss()
	if preview and source.has_meta("inspect_timer"):
		# A pooled icon can change effects while the pointer stays still.
		if shown != source.get_meta("inspect"):
			_dismiss()
		else:
			preview.get_node("%Timer").text = source.get_meta("inspect_timer").call()
	if moving or (held and preview):
		return
	var over := viewport.gui_get_focus_owner() if keyboard else viewport.gui_get_hovered_control()
	if preview and over and (over==preview or preview.is_ancestor_of(over)):
		away = 0
		return
	while over and not over.has_meta("inspect"):
		over = over.get_parent_control()
	if over and not get_parent().is_ancestor_of(over):
		over = null
	if suppressed and over == suppressed: return
	suppressed = null
	if not over:
		away += delta
		if away > 0.22: _dismiss()
		return
	if over != source:
		if preview:
			away += delta
			if away < 0.13: return
		_dismiss()
		source = over
	away = 0
	var data: Dictionary = over.get_meta("inspect")
	if preview:
		if shown == data:
			if source_rect != source.get_global_rect():
				_fit_card(preview)
			return
		_dismiss()
		source = over
		hovering = 0.16
	hovering += delta
	if hovering >= 0.16 or held:
		_show_card(data)


func _style(bg: Color,border: Color):
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(2)
	s.set_corner_radius_all(7)
	s.content_margin_left = 18
	s.content_margin_right = 18
	s.content_margin_top = 14
	s.content_margin_bottom = 14
	s.shadow_color = Color(0,0,0,0.48)
	s.shadow_size = 12
	return s


func _text(parent,caption,px=20,tint=WHITE,wrap=true):
	var l := Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.text = caption
	l.add_theme_font_size_override("font_size",px)
	l.add_theme_color_override("font_color",tint)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(l)
	return l


func _rule(parent):
	var line := ColorRect.new()
	line.color = Color("756448")
	line.custom_minimum_size.y = 1
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(line)


func _tool(parent,id):
	var b := Button.new()
	b.name = id
	b.text = "Pin" if id == "pin" else "×"
	b.custom_minimum_size = Vector2(44,32)
	b.add_theme_font_size_override("font_size",15 if id == "pin" else 22)
	b.add_theme_color_override("font_color",GOLD)
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	parent.add_child(b)
	return b


func pin_snapshot(info: Dictionary, origin: Control) -> void:
	_dismiss()
	source = origin
	_show_card(info)
	_pin(preview)


func _pin(card):
	if card == preview:
		suppressed = source
		preview = null
		source = null
		card.get_node("%Glossary").visible = not card.get_node("%Glossary").text.is_empty()
		hovering = 0
		card.get_node("%Hint").text = "Pinned   ·   Drag to move   ·   Esc to close"
		card.get_node("%Pin").button_pressed = true
		card.get_node("%Pin").text = "Pinned"
		card.add_theme_stylebox_override("panel",_style(Color("0c1721fc"),MINT))
		pinned.emit(shown)


func _drag(event,card):
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		_pin(card)
		move_child(card,-1)
		moving = card
		offset_in_card = event.global_position-card.position


func _show_card(info: Dictionary):
	shown = info
	var width := WIDTH if info.has("icon") else 380 if info.has("weapon_stats") else 338
	var card := PanelContainer.new()
	preview = card
	add_child(card)
	preload("res://app/screen.gd").enter(card,"dialog")
	card.custom_minimum_size.x = width
	card.add_theme_stylebox_override("panel",_style(Color("0c1721fc"),Color("bc9455")))
	card.mouse_default_cursor_shape = Control.CURSOR_MOVE
	card.gui_input.connect(_drag.bind(card))
	var list := VBoxContainer.new()
	list.mouse_filter = Control.MOUSE_FILTER_PASS
	list.add_theme_constant_override("separation",7)
	card.add_child(list)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_theme_constant_override("separation",8)
	list.add_child(row)
	if info.has("icon"):
		var holder := Control.new()
		holder.custom_minimum_size = Vector2(46,46)
		holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(holder)
		var picture := Icon.new()
		picture.visual = info.icon
		picture.position = Vector2(22,23)
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		holder.add_child(picture)
	var heading := VBoxContainer.new()
	heading.mouse_filter = Control.MOUSE_FILTER_PASS
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(heading)
	_text(heading,info.kind.to_upper(),12,MINT)
	_text(heading,info.title,20,GOLD).add_theme_font_override("font",serif)
	var pin = _tool(row,"pin")
	pin.name = "Pin"
	pin.owner = card
	pin.unique_name_in_owner = true
	pin.toggle_mode = true
	pin.pressed.connect(func():
		if card==preview: _pin(card)
		else: card.queue_free())
	_tool(row,"close").pressed.connect(func():
		if card == preview:
			suppressed = source
			_dismiss()
		else:
			card.queue_free())
	_rule(list)
	if info.has("weapon_stats"):
		preload("res://party/unit_stats.gd").row(list,info.weapon_stats,Rect2(),14,8)
	if info.has("metrics"): Content.SkillStats.details(list,info.metrics)
	elif info.get("cost",""): _text(list,info.cost,16,BLUE)
	if info.get("body",""): _text(list,info.body,16)
	if is_instance_valid(source) and source.has_meta("inspect_timer"):
		var timer = _text(list,source.get_meta("inspect_timer").call(),16,BLUE)
		timer.name = "Timer"
		timer.owner = card
		timer.unique_name_in_owner = true
	if info.get("traits",""): _text(list,info.traits,15,MINT)
	if info.get("extra",""): _text(list,info.extra,15,DIM)
	var glossary = _text(list,info.get("glossary",""),14,BLUE)
	glossary.name = "Glossary"
	glossary.owner = card
	glossary.unique_name_in_owner = true
	glossary.visible = held and not glossary.text.is_empty()
	_rule(list)
	var hint = _text(list,LOCK if held else REST,13,GOLD)
	hint.name = "Hint"
	hint.owner = card
	hint.unique_name_in_owner = true
	card.size = Vector2(width,1)
	_fit_card(card)
	card.resized.connect(_fit_card.bind(card))
	card.minimum_size_changed.connect(func(): card.reset_size())
