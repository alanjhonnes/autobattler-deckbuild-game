extends RefCounted

## Small, cached vector glyphs shared by dropdowns, skill slots and build summaries.
const PROFESSIONS := {
	"Warrior":["ff9988","M3 15V9Q4 3 12 3T21 9V15L16 21L14 12L19 9H5L10 12L8 21Z M12 3V8"],
	"Cleric":["86e4de","M9 3H15V9H21V15H15V21H9V15H3V9H9Z M12 7V17M7 12H17"],
	"Ranger":["99e58b","M3 21L20 4M20 4L18 11L13 6Z M5 5Q15 0 19 5Q24 10 19 19Z M3 15L9 21"],
	"Paladin":["ffda75","M3 5L12 2L21 5V11Q21 17 12 22Q3 17 3 11Z M8 10H16M12 6V16"],
	"Sorcerer":["84bdff","M12 2L15 9L22 12L15 15L12 22L9 15L2 12L9 9Z M4 3L6 5M18 19L20 21M18 5L20 3M4 21L6 19"],
	"Warlock":["d89aff","M2 3L8 8L12 5L16 8L22 3L19 12L12 21L5 12Z M7 12Q12 7 17 12Q12 17 7 12Z M12 11V13"]
}
const WEAPONS := {
	WeaponDefinition.Shape.SWORD:"M7 14L16 3L21 3L21 8L10 17Z M4 11L13 20M8 16L3 21",
	WeaponDefinition.Shape.BOW:"M3 3Q20 12 3 21V3M3 12H22L18 8M22 12L18 16",
	WeaponDefinition.Shape.SCEPTER:"M12 21V11M9 19H15M7 6L12 1L17 6L12 11Z M4 7L8 12H16L20 7",
	WeaponDefinition.Shape.HAMMER:"M9 3L21 15L17 19L5 7Z M11 13L4 21L2 19L9 11M8 9L11 6M15 16L18 13",
	WeaponDefinition.Shape.STAFF:"M8 22L10 12Q4 7 10 3Q17 0 18 6Q18 11 13 9Q10 8 13 6M13 12L11 22",
	WeaponDefinition.Shape.WAND:"M3 19L11 11L13 13L5 21Z M17 1L18 6L23 7L18 8L17 13L16 8L11 7L16 6Z M6 4V8M4 6H8",
	WeaponDefinition.Shape.NONE:"M4 13V8H8V5H12V4H16V7H20V15L16 21H9Z M8 8V12M12 5V11M16 7V11"
}
static var cache := {}

static func _icon(path: String, color: String, framed: bool) -> Texture2D:
	var key := path+color+str(framed)
	if not cache.has(key):
		var edge := '<rect x="0.6" y="0.6" width="22.8" height="22.8" fill="#151a2e" stroke="#ffcf77"/>' if framed else ""
		var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24">'+edge
		svg += '<path transform="translate(3 3) scale(.75)" fill="none" stroke="#'+color+'" stroke-width="2.2" stroke-linejoin="round" stroke-linecap="round" d="'+path+'"/></svg>'
		var image := Image.new()
		image.load_svg_from_string(svg,2.0)
		var texture := ImageTexture.create_from_image(image)
		texture.set_size_override(Vector2i(36,36) if framed else Vector2i(24,24))
		cache[key] = texture
	return cache[key]

static func profession(id: String, framed := false) -> Texture2D:
	var glyph: Array = PROFESSIONS.get(id,["f2c277","M12 2L22 12L12 22L2 12Z M8 12H16M12 8V16"])
	return _icon(glyph[1],glyph[0],framed)

static func weapon(data: WeaponDefinition) -> Texture2D:
	return _icon(WEAPONS[data.shape],"ffd394",false)
