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
	"bombardier":preload("res://content/units/bombardier.tres"),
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

## Main encounters advance the quest. Other expeditions can be repeated independently.
const ENCOUNTERS := {
	"road":{
		"main":{"name":"Clear the road"},
		"patrol":{"name":"The lost patrol","waves":[["guard","guard"]],"level":2,"power":1.0,"gold":26,"xp":48},
		"den":{"name":"Burrower den","waves":[["burrower"],["burrower","guard"]],"level":2,"power":0.7,"gold":23,"xp":42}
	},
	"wood":{
		"main":{"name":"Find the scout"},
		"ambush":{"name":"Briar ambush","waves":[["burrower","burrower","guard"]],"level":3,"gold":32,"xp":65},
		"ridge":{"name":"Fire on the ridge","waves":[["guard","escort"],["bombardier","guard"]],"level":3,"gold":30,"xp":58}
	},
	"mine":{
		"main":{"name":"Rescue Garrick"},
		"shaft":{"name":"The lower shaft","waves":[["burrower","burrower"],["burrower","burrower","burrower"]],"power":1.2,"gold":24,"xp":50},
		"forge":{"name":"The broken forge","waves":[["escort","bombardier"],["guard","bombardier","bombardier"]],"level":4,"gold":38,"xp":68}
	},
	"keep":{
		"main":{"name":"The Hollow Warden"},
		"gate":{"name":"Storm the gate","waves":[["guard","escort","guard"],["escort","escort","bombardier"]],"level":4,"gold":33,"xp":64},
		"tower":{"name":"Siege tower","waves":[["bombardier","bombardier"],["warden","bombardier"]],"level":6,"gold":50,"xp":95}
	}
}

static func mission(site: String, key: String) -> Dictionary:
	return SITES[site].merged(ENCOUNTERS[site][key],true)

static func capacity(site: String) -> int:
	return SITES[site].get("limit",DEFAULT_LIMIT)

static func gain(base: int, level: int, highest: int, enemy: int) -> int:
	# The bonus stops growing on easy fights, even with a veteran in reserve.
	var gap := mini(highest-level, maxi(0,enemy-level+1))
	return roundi(base*(1.0+CATCH_UP*clampi(gap,0,4)))

static func lineup(site: String, wave: int, roll: int, key := "main") -> Array:
	var group: Array = mission(site,key).waves[wave].duplicate()
	if site == "wood" and key == "main" and roll % 2:
		group = ["escort","guard"]
	return group
