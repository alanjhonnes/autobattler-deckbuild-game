extends RefCounted

const TABLE = preload("res://content/progression.tres")
const TIERS := [
	{"name":"Basic","gold":30,"level":1,"quest":""},
	{"name":"Advanced","gold":80,"level":3,"quest":""},
	{"name":"Expert","gold":180,"level":5,"quest":""},
	{"name":"Master","gold":400,"level":1,"quest":"keep"}
]
const ADVANCED := ["heavy_blow","keen_strike","brace","venom_dart","replenishing_strike","life_flask",
	"lacerate","ignite","blinding_shot","frostbolt","apply_bandage"]
const EXPERT := ["berserkers_fury","hunters_fury","divine_protection","iron_resolve",
	"arcane_acceleration","dark_focus","gladiators_defense","battle_rage","flurry",
	"tigers_reflexes","monkeys_agility","endure_pain","lions_fortitude","arcane_renewal"]
const MASTER_RULE = preload("res://content/ai/charged_attack.tres")

static func tier(key: String) -> Dictionary:
	if key == MASTER_RULE.skill.id:
		return TIERS[3]
	if key in EXPERT:
		return TIERS[2]
	if key in ADVANCED:
		return TIERS[1]
	return TIERS[0]

# Levels cost 100, 150, 225, 325, 450... The increase grows by 25 each time.
static var thresholds := _thresholds()

static func _thresholds() -> PackedInt32Array:
	var result := PackedInt32Array([0])
	var cost := 100
	for current in range(1,TABLE.max_level):
		result.append(result[-1]+cost)
		cost += 25*(current+1)
	return result

static func level(xp: int) -> int:
	return clampi(thresholds.bsearch(xp,false),1,TABLE.max_level)

static func start_xp(current: int) -> int:
	return thresholds[current-1]

static func needed(current: int) -> int:
	return thresholds[current]-start_xp(current) if current < TABLE.max_level else 0

static func progress(xp: int) -> String:
	var current := level(xp)
	if current == TABLE.max_level:
		return "MAX"
	return "%d / %d XP" % [xp-start_xp(current),needed(current)]

static func convert_legacy(xp: int) -> int:
	# Version 1 awarded a level every 100 XP. Preserve the fraction already earned.
	var current := mini(1+floori(xp/100.0),TABLE.max_level)
	return start_xp(current)+floori((xp%100)*needed(current)/100.0)
