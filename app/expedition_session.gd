extends "res://app/battle_session.gd"

const Party = preload("res://expedition/party.gd")
var party: Party

func _init(value: Party) -> void:
	banner = "EXPEDITION"
	allow_restart = false
	allow_party = false
	party = value

func prepare(state: BattleState, previous: BattleState) -> void:
	if previous:
		party.carry_between_fights(state,previous)
		fallen = previous.fallen_heroes()
	else:
		party.apply(state)
		fallen = party.fallen
