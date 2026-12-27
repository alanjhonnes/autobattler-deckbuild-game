extends "res://app/battle_session.gd"

const Adventure = preload("res://party/adventure.gd")
const Camp = preload("res://app/camp.gd")
signal checkpoint(run: Adventure)
var run: Adventure

func _init(value: Adventure) -> void:
	run = value
	route = run.fights
	start = run.completed

func current(_index: int) -> EncounterDefinition:
	return run.current()

func prepare(state: BattleState, _previous: BattleState) -> void:
	run.apply_resources(state)
	fallen.assign([] if run.at_camp else run.fallen)

func restart() -> void:
	run.restart()
	route = run.fights
	checkpoint.emit(run)

func intermission() -> Control:
	if not run.at_camp:
		return null
	var camp := Camp.new()
	camp.run_state = run
	return camp

func resume() -> int:
	run.at_camp = false
	checkpoint.emit(run)
	return run.completed

func finish(index: int, state: BattleState) -> bool:
	var old := run.party.level
	run.resolve(index,state)
	checkpoint.emit(run)
	if state.outcome == "Victory":
		gain_cue = "level" if run.party.level > old else ("xp" if run.reward else "")
		reward = "+%d XP" % run.reward if run.reward else "Max level"
		if run.party.level > old:
			reward += "   ·   Level %d" % run.party.level
		if run.at_camp:
			next_label = "Party camp"
	return not run.finished

func header() -> Dictionary:
	var level := run.party.level
	var table = Adventure.TABLE
	var base: int = table.thresholds[level-1]
	var goal: int = table.thresholds[level] - base if level < table.max_level else 0
	var points := 0
	for build in run.party.builds.values():
		points += build.remaining()
	return {"level":level,"progress":run.xp-base,"goal":goal,"points":points}
