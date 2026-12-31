extends "res://combat/view/radial_icon_grid.gd"

const Badge = preload("res://combat/view/status_icon.gd")


func _init() -> void:
	super()
	column_count = 6


func refresh(badges: Array, first_row: int) -> void:
	var start := mini(first_row,overflow_rows(badges.size()))*column_count
	for i in layout_icons(badges.size(),start):
		var badge: Badge = badges[start+i]
		var cell := get_child(i) as Control
		var icon := cell.get_child(0) as Icon
		# The combat badge already groups stacks and tracks the next expiry.
		var info: Dictionary = badge.hit_area.get_meta("inspect")
		if not cell.visible or not is_same(cell.get_meta("inspect",{}),info):
			cell.accessibility_name = badge.accessibility_name
			Inspect.bind(cell,info)
			cell.set_meta("inspect_timer",badge.hit_area.get_meta("inspect_timer"))
			icon.visual = badge.visual
			icon.queue_redraw()
		icon.progress = badge.fraction if badge.active.timed else 1.0
		cell.show()
