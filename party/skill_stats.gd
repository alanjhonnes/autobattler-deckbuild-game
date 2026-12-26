extends RefCounted

const Icons = preload("res://party/build_icons.gd")
const GLYPHS := {
	"Cooldown":["80d7ee","M4 10A8.5 8.5 0 1 1 5 17M4 4V10H10M12 7V12L16 14"],
	"Energy":preload("res://party/unit_stats.gd").GLYPHS["Energy"],
	"Adrenaline":["ff9d72","M12 2L21 12L12 22L3 12Z M12 8L15 12L12 16L9 12Z"],
	"Activation":["f5d08d","M5 2H19M5 22H19M7 2V6L17 18V22M17 2V6L7 18V22M9 6H15M10 19H14"],
	"Recovery":["87e1b5","M2 12H7L10 4L14 20L17 12H22"],
	"Passive":["ffcf73","M2 12Q12 -1 22 12Q12 25 2 12Z M9 12A3 3 0 1 0 15 12A3 3 0 1 0 9 12M12 1V3M12 21V23"],
	"Stance":["82dfbc","M12 2L21 6V12Q20 18 12 22Q4 18 3 12V6Z M7 13L12 8L17 13M12 8V17"],
	"Attack":["ffab84","M7 14L16 3L21 3L21 8L10 17Z M4 11L13 20M8 16L3 21"],
	"Spell":["c8a0ff","M12 2L15 9L22 12L15 15L12 22L9 15L2 12L9 9Z M4 3V7M2 5H6M19 17V21M17 19H21"],
	"Instant":["ffe293","M2 6H10L6 12H12L8 18L22 9H14L18 4"],
	"Free":["9bc9ba","M12 12C0 -3 -1 27 12 12C25 -3 24 27 12 12"]
}

static func texture(key: String) -> Texture2D:
	var glyph: Array = GLYPHS[key]
	return Icons._icon(glyph[1],glyph[0],false)

static func kind(skill: SkillDefinition) -> String:
	if skill.timing == SkillDefinition.Timing.WEAPON:
		return "Attack"
	if skill.timing == SkillDefinition.Timing.CAST:
		return "Spell"
	for effect in skill.all_effects():
		for status in effect.referenced_statuses():
			if status and status.category==StatusDefinition.Category.STANCE:
				return "Stance"
	return "Instant"

static func icon(parent: Node, key: String, pos := Vector2.ZERO, extent := 21) -> TextureRect:
	var image := TextureRect.new()
	image.texture = texture(key)
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.custom_minimum_size = Vector2.ONE*extent
	image.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	image.position = pos
	image.accessibility_name = key
	parent.add_child(image)
	return image

static func _row(parent: Node, gap: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",gap)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(row)
	return row

static func _label(parent: Node, text: String, px: int, ink: Color) -> void:
	var label := Label.new()
	label.text = text
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size",px)
	label.add_theme_color_override("font_color",ink)
	parent.add_child(label)

static func _pair(parent: Node, key: String, text: String, px := 14) -> void:
	var pair := _row(parent,2)
	icon(pair,key,Vector2.ZERO,px+7)
	_label(pair,text,px,Color(GLYPHS[key][0]))

static func _costs(row: Control, values: Dictionary, compact: bool) -> void:
	for key in ["Energy","Adrenaline"]:
		if values[key]:
			_pair(row,key,str(values[key]) + ("" if compact else " "+key.to_lower()),13 if compact else 14)
	if not values.Energy and not values.Adrenaline:
		_pair(row,"Free","Free",13 if compact else 14)

static func summary(parent: Control, values: Dictionary, pos: Vector2) -> void:
	var row := _row(parent,9)
	row.position = pos
	_pair(row,values.type,values.type,13)
	_costs(row,values,true)
	_pair(row,"Cooldown","%ss" % str(values.Cooldown),13)

static func details(parent: Control, values: Dictionary) -> void:
	var row := _row(parent,14)
	_pair(row,values.type,values.type)
	_costs(row,values,false)
	var times := _row(parent,8)
	for key in ["Activation","Recovery","Cooldown"]:
		var column := VBoxContainer.new()
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		column.add_theme_constant_override("separation",0)
		column.mouse_filter = Control.MOUSE_FILTER_IGNORE
		times.add_child(column)
		_pair(column,key,key,13)
		_label(column,values.Activation if key=="Activation" else "%.2fs" % values[key],15,Color("f4eddb"))
