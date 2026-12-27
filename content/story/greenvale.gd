extends RefCounted

const STARTERS := ["Warrior","Ranger","Cleric","Paladin","Sorcerer","Warlock"]
const COMPANIONS := {"Mira":["Cleric",1], "Rowan":["Ranger",2], "Garrick":["Warrior",3]}
const LEVEL_XP := 100
const DEFAULT_LIMIT := 3
const PRICE := 30
const QUEST_GOLD := 15
const CATCH_UP := 0.25
const ENEMIES := {
	"guard":preload("res://content/units/guard.tres"),
	"escort":preload("res://content/units/escort.tres"),
	"burrower":preload("res://content/units/burrower.tres"),
	"warden":preload("res://content/units/warden.tres")
}
const SITES := {
	"road":{"title":"Windward Grasslands","kind":"Hunting grounds","limit":1,"level":1,
		"gold":20,"xp":40,"waves":[["guard"]],"power":0.8,"arena":"forest"},
	"wood":{"title":"Alderwood","kind":"Hunting grounds","limit":2,"level":2,
		"gold":25,"xp":55,"waves":[["burrower","guard"]],"power":0.85,"arena":"forest"},
	"mine":{"title":"The Ember Mines","kind":"Dungeon","level":3,
		"gold":20,"xp":45,"waves":[["guard","guard"],["escort"],["burrower","guard"],["escort","escort"],["warden"]],
		"power":0.85,"arena":"ashlands"},
	"keep":{"title":"Hollow Keep","kind":"Stronghold","limit":4,"level":5,
		"gold":80,"xp":100,"waves":[["warden","escort","guard"]],"power":1.4,"arena":"ruins"}
}

static func capacity(site: String) -> int:
	return SITES[site].get("limit",DEFAULT_LIMIT)

static func gain(base: int, level: int, highest: int, enemy: int) -> int:
	# The bonus stops growing on easy fights, even with a veteran in reserve.
	var gap := mini(highest-level, maxi(0,enemy-level+1))
	return roundi(base*(1.0+CATCH_UP*clampi(gap,0,4)))

static func lineup(site: String, wave: int, roll: int) -> Array:
	var group: Array = SITES[site].waves[wave].duplicate()
	if site == "wood" and roll % 2:
		group = ["escort","guard"]
	return group
