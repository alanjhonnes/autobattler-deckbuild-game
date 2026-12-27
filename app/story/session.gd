extends "res://app/battle_session.gd"

const Campaign = preload("res://story/campaign.gd")
var campaign: Campaign
var attempt: int

func _init(value: Campaign) -> void:
	campaign = value
	banner = "STORY"
	allow_restart = false
	allow_party = false
	display_index = value.data.wave
	display_count = Campaign.Region.SITES[value.data.site].waves.size()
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
