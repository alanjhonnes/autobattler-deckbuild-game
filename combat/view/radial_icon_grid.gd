extends Control

const Icon = preload("res://combat/view/cooldown_icon.gd")
const Inspect = preload("res://app/inspect.gd")
var column_count := 10


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


func overflow_rows(count: int) -> int:
	return maxi(0,ceili(float(count)/column_count)-maxi(1,floori(size.y/37.)))


func layout_icons(count: int, start: int) -> int:
	var rows := maxi(1,mini(ceili(float(count)/column_count),floori(size.y/37.)))
	var capacity := mini(count-start,rows*column_count)
	var pitch := minf(72,minf(size.y/rows,size.x/maxi(1,mini(capacity,column_count))))
	var extent := pitch-8
	for i in capacity:
		if i == get_child_count():
			var tile := Control.new()
			tile.hide()
			tile.mouse_filter = MOUSE_FILTER_PASS
			var symbol := Icon.new()
			symbol.mouse_filter = MOUSE_FILTER_IGNORE
			tile.add_child(symbol)
			add_child(tile)
		var cell := get_child(i) as Control
		var row := floori(float(i)/column_count)
		var columns := mini(column_count,capacity-row*column_count)
		var origin := (size-Vector2(columns,rows)*pitch)/2
		cell.size = Vector2.ONE*extent
		cell.position = (origin+Vector2(i%column_count,row)*pitch+Vector2.ONE*4).round()
		var icon := cell.get_child(0) as Icon
		icon.position = cell.size/2
		icon.scale = Vector2.ONE*extent/40.
	for i in range(capacity,get_child_count()):
		get_child(i).hide()
	return capacity
