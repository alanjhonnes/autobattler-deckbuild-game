extends Button

## In-screen rows keep the floating cards reachable while comparing weapons.
signal item_selected(index: int)
const Inspect = preload("res://app/inspect.gd")
const UnitStats = preload("res://party/unit_stats.gd")
var choices: Array[WeaponDefinition] = []
var item_count: int:
	get: return choices.size()
var menu: PanelContainer
var selected := 0
var style_row: Callable


func configure(build, style: Callable) -> void:
	style_row = style
	choices.assign(build.weapon_options())
	selected = choices.find(build.equipped)
	text = get_item_text(selected)
	disabled = choices.size() == 1
	var help := "Choose a secondary to unlock another weapon." if disabled else "Switching returns incompatible skills to the pool."
	Inspect.bind(self,{"kind":"Equipment","title":"Weapon","weapon_stats":UnitStats.weapon(choices[selected]),"body":help,"side":true})
	pressed.connect(_toggle)
	if not disabled:
		var arrow := Label.new()
		arrow.text = "⌄"
		arrow.position = Vector2(size.x-23,4)
		arrow.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(arrow)


func get_item_text(index: int) -> String:
	return choices[index].title


func _toggle() -> void:
	if menu:
		_close()
		return
	menu = PanelContainer.new()
	menu.name = "WeaponMenu"
	menu.position = position + Vector2(0,size.y+2)
	menu.custom_minimum_size.x = size.x
	var rows := VBoxContainer.new()
	menu.add_child(rows)
	for i in choices.size():
		var option := Button.new()
		option.text = get_item_text(i)
		option.custom_minimum_size.y = 40
		option.add_theme_font_size_override("font_size",14)
		style_row.call(option,false,i == selected)
		var data := choices[i]
		Inspect.bind(option,{"side":true,"kind":"Weapon","title":data.title,"weapon_stats":UnitStats.weapon(data)})
		option.pressed.connect(_choose.bind(i))
		rows.add_child(option)
	get_parent().add_child(menu)
	for i in range(1, rows.get_child_count()):
		var previous := rows.get_child(i - 1) as Button
		var current := rows.get_child(i) as Button
		previous.focus_neighbor_bottom = previous.get_path_to(current)
		current.focus_neighbor_top = current.get_path_to(previous)
	rows.get_child(selected).grab_focus()


func _choose(index: int) -> void:
	_close()
	item_selected.emit(index)


func _close() -> void:
	if menu:
		menu.hide()
		menu.queue_free()
		menu = null
		grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if menu and event.is_action_pressed("ui_cancel"):
		_close()
		get_viewport().set_input_as_handled()


func _input(event: InputEvent) -> void:
	if not menu or not event is InputEventMouseButton or not event.pressed:
		return
	var over := get_viewport().gui_get_hovered_control()
	if over and (over == self or menu == over or menu.is_ancestor_of(over) or over.get_canvas_layer_node() != get_canvas_layer_node()):
		return
	_close()


func get_item_id(index: int) -> StringName:
	return choices[index].id
