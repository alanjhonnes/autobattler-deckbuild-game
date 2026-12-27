extends "res://app/battle_session.gd"

const Campaign = preload("res://story/campaign.gd")
var campaign: Campaign
var attempt: int

func _init(value: Campaign) -> void:
	campaign = value
	banner = "STORY"
	allow_restart = false
	allow_party = false
	display_index = value.fight_index()
	display_count = Campaign.Region.fight_count(value.data.site,value.data.mission)
	var mission := value.current_mission()
	boss_finale = mission.get("boss_finale",false) and value.data.wave == mission.waves.size()-1
	attempt = value.data.attempt
	route.append(value.encounter())

func prepare(state: BattleState, _previous: BattleState) -> void:
	campaign.prepare(state)

func finish(_index: int, state: BattleState) -> bool:
	if campaign.resolve(attempt,state):
		reward = "Return to Greenvale" if state.outcome != "Victory" else "Rewards earned"
		if campaign.data.site:
			reward = "Next fight   ·   " + Campaign.Region.SITES[campaign.data.site].title
		completed.emit(state)
	return false
