extends RefCounted

## Appearance only. The icon, wind-up, projectile and impact share a palette.
## Columns are motif, tint, peak light energy and flight time in combat ticks.
const STYLES := {
	&"basic_attack": [&"cut", Color("ffe4b5"), 0.0, 0],
	&"raid": [&"thrust", Color("ff9b75"), 0.0, 0],
	&"venom_strike": [&"claw", Color("b7ec65"), 0.0, 0],
	&"bite": [&"fangs", Color("a9f473"), 0.0, 0],
	&"venom_dart": [&"dart", Color("9ae992"), 0.35, 16],
	&"execute": [&"cross", Color("ffac73"), 0.92, 0],
	&"keen_strike": [&"crescent", Color("dea6ff"), 0.36, 0],
	&"quick_strike": [&"double", Color("ffe194"), 0.0, 0],
	&"heavy_blow": [&"quake", Color("fe8584"), 0.6, 0],
	&"sweep": [&"wave", Color("ffb558"), 0.4, 0],
	&"charged_attack": [&"eclipse", Color("b16dff"), 1.65, 0],
	&"barrage": [&"mortar", Color("ff7446"), 1.35, 23],
	&"fireball": [&"flame", Color("ff9364"), 1.75, 22],
	&"mark": [&"sight", Color("7aeac9"), 0.0, 12],
	&"interrupt": [&"shatter", Color("85beff"), 0.95, 13],
	&"silence": [&"seal", Color("ce91ff"), 0.78, 0],
	&"aegis": [&"ward", Color("f6dc85"), 1.0, 0],
	&"brace": [&"guard", Color("a6d6f5"), 0.0, 0],
	&"heal": [&"bloom", Color("79edaa"), 1.05, 0],
	&"purify": [&"spiral", Color("73dcff"), 1.1, 0],
	&"rally": [&"sunrise", Color("f9dd86"), 0.74, 0],
}
const WEAPONS := {
	"Bow": [&"arrow", Color("c8e7df"), 0.0, 13],
	"Staff": [&"bolt", Color("ff9466"), 0.3, 16],
	"Scepter": [&"bolt", Color("88d9ff"), 0.3, 16],
	"Wand": [&"bolt", Color("cc8dff"), 0.3, 16],
	"Two-handed hammer": [&"thrust", Color("ffdc96"), 0.0, 0],
}

var motif: StringName
var tint: Color
var power: float
var flight: int


func _init(id: StringName, source: CombatantDefinition) -> void:
	var style: Array = STYLES.get(id, STYLES[&"basic_attack"])
	if id == &"basic_attack":
		style = WEAPONS.get(source.equipped_weapon, style)
	elif id == &"raid" and source.title == "Bombardier":
		style = [&"bolt", Color("ff8960"), 0.32, 14]
	motif = style[0]
	tint = style[1]
	power = style[2]
	flight = style[3]


static func icon_color(id: StringName) -> Color:
	return STYLES[id][1] if STYLES.has(id) else Color.WHITE
