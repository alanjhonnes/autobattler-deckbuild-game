extends RefCounted

## One session per battle screen. The default session supports practice and previews.
signal completed(state: BattleState)
signal discovered(id: StringName)

# Snapshot the encounter role before completion mutates campaign or expedition progress.
var boss_finale := false
var gain_cue := ""
var banner := ""
var allow_restart := true
var allow_party := true
var display_index := -1
var display_count := 0
var reward := ""
var next_label := ""
var fallen: Array[String] = []
var route: Array[EncounterDefinition] = []
var start := 0

func current(index: int) -> EncounterDefinition:
	return route[index]

func prepare(state: BattleState, previous: BattleState) -> void:
	if previous:
		state.carry_party_from(previous)

## Return true to play the next stage after the recap.
func finish(index: int, state: BattleState) -> bool:
	if state.outcome == "Victory" and index + 1 < route.size():
		return true
	completed.emit(state)
	return false

func header() -> Dictionary:
	return {}

func restart() -> void:
	pass

func intermission() -> Control:
	return null

func resume() -> int:
	return start
