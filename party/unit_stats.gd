extends RefCounted

const Icons = preload("res://party/build_icons.gd")
const GLYPHS := {
	"Health":["ff8997","M12 21L4 13C-3 5 7 -1 12 6C17 -1 27 5 20 13Z M7 11H10L12 8L14 14L16 11H18"],
	"Energy":["6ec5ff","M14 2L4 14H11L9 22L20 9H13Z"],
	"Energy regeneration":["6ae0cc","M3 14A9 9 0 1 1 8 20M2 9L3 15L8 12M12 7V15M8 11H16"],
	"Armor":["b6caff","M4 5L12 2L20 5V12Q19 18 12 22Q5 18 4 12Z M12 6V18M7 8L12 6L17 8"],
	"Attack damage":["ffac7c","M3 3L8 4L18 15L15 18L4 8Z M12 20L20 12M17 17L21 21M14 3V7M18 6L21 3M18 10H22"],
	"Attack time":["ffda8b","M9 2H15M12 2V5M18 7L21 4M12 5A8.5 8.5 0 1 1 11.99 5M12 9V14L16 12"],
	"DPS":["caa3ff","M3 20V16M9 20V13M15 20V15M21 20V10M2 11L9 6L14 9L21 2M15 2H21V8"]
}
static var textures := {}

static func texture(key: String) -> Texture2D:
	if not textures.has(key):
		var glyph: Array = GLYPHS[key]
		textures[key] = Icons._icon(glyph[1],glyph[0],false)
	return textures[key]

static func draw(canvas: CanvasItem, key: String, x: float, y: float, extent := 20.0) -> void:
	canvas.draw_texture_rect(texture(key),Rect2(x,y,extent,extent),false)

static func icon(parent: Node, key: String, pos := Vector2.ZERO, extent := 21) -> TextureRect:
	var item := TextureRect.new()
	item.texture = texture(key)
	item.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	item.custom_minimum_size = Vector2.ONE*extent
	item.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	item.position = pos
	item.accessibility_name = key
	parent.add_child(item)
	return item

static func attacks(stats: CombatantState.Stats) -> Dictionary:
	var interval := stats.weapon_time()
	var damage := roundi(stats.attack_value())
	var active := is_finite(interval) and interval>0
	return {"Attack damage":"%d damage" % damage,
		"Attack time":"%.2fs / hit" % interval if active else "Paused",
		"DPS":"%.2f DPS" % (damage/interval if active else 0.0)}

static func weapon(data: WeaponDefinition) -> Dictionary:
	var wielder := CombatantDefinition.new()
	wielder.weapon = data
	return attacks(CombatantState.Stats.new(wielder))

static func vitals(stats: CombatantState.Stats) -> Dictionary:
	return {"Health":"%d HP" % stats.max_health, "Energy":"%d EN" % stats.max_energy,
		"Energy regeneration":"+%s/s" % str(stats.get_value(CombatStat.Type.ENERGY_REGEN)),
		"Armor":"%d armor" % stats.get_value(CombatStat.Type.ARMOR)}

static func row(parent: Control, values: Dictionary, bounds := Rect2(), px := 14, gap := 10) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.position = bounds.position
	line.size = bounds.size
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_theme_constant_override("separation",gap)
	parent.add_child(line)
	for key in values:
		var pair := HBoxContainer.new()
		pair.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pair.add_theme_constant_override("separation",2)
		line.add_child(pair)
		icon(pair,key,Vector2.ZERO,px+7)
		var value := Label.new()
		value.text = values[key]
		value.accessibility_name = key+" "+value.text
		value.mouse_filter = Control.MOUSE_FILTER_IGNORE
		value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		value.add_theme_font_size_override("font_size",px)
		value.add_theme_color_override("font_color",Color("e5ecf3"))
		pair.add_child(value)
	return line
