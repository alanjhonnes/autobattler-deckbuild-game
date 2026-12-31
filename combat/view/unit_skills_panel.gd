extends "res://combat/view/radial_icon_grid.gd"

var unit: CombatantState
var offset := 0

var revision := -1
var passive_visual := SkillVisual.new()


func _init() -> void:
	super()
	passive_visual.icon = &"seal"
	passive_visual.tint = Color("d3a2fa")


func overflow(actor: CombatantState) -> int:
	var count := actor.loadout.slots.size()+int(actor.loadout.passive != null)
	return overflow_rows(count)


func refresh(actor: CombatantState, first_row := 0) -> void:
	var start := mini(first_row,overflow(actor))*column_count
	var rebuild := unit != actor or offset != start or revision != actor.stats.revision
	revision = actor.stats.revision
	unit = actor
	offset = start
	var count := unit.loadout.slots.size()+int(unit.loadout.passive != null)
	for i in layout_icons(count,offset):
		var slot := unit.loadout.get_slot(offset+i)
		var cell := get_child(i) as Control
		var icon := cell.get_child(0) as Icon
		if rebuild or not cell.visible:
			icon.visual = SkillVisual.for_skill(slot.definition,unit.definition) if slot else passive_visual
			icon.queue_redraw()
			var title := slot.definition.title if slot else unit.loadout.passive.title
			cell.accessibility_name = title
			if slot:
				var rules := unit.definition.priorities
				var rule := rules[offset+i] if offset+i < rules.size() else null
				Inspect.bind(cell,Inspect.Content.describe(slot.definition,unit.definition,rule,rule != null and rule.manual_only,unit.display_name,unit.stats))
			else:
				Inspect.hint(cell,title,unit.loadout.passive.describe())
		icon.progress = slot.recharge_progress(unit) if slot else 1.
		cell.show()
