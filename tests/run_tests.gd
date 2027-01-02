extends SceneTree

const ENCOUNTER := preload("res://content/encounters/mark_and_execute.tres")
const SUITES := ["enemy_editor", "workbench", "skill_editor", "vfx_editor", "vfx_timeline", "skill_combos", "skill_visuals", "skill_scaling", "skill_types", "status_stacking", "dynamic_skills", "combat_mechanics", "reaction_chain", "combat_architecture", "ailments", "story", "adventure", "battle_state", "skill_effect", "priority_ai", "cleric", "group", "metrics", "professions", "manual", "action_lifecycle", "battle_simulation", "extensibility", "expedition", "starter_healing", "stances", "stat_resolver", "effect_resolution", "passives", "warrior_ranger"]
var failures := 0
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var selected: Array = SUITES.duplicate()
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--suite="): selected = [argument.trim_prefix("--suite=")]
	for suite in selected:
		if suite not in SUITES:
			check(false, "Unknown suite: " + str(suite))
			continue
		var script := load("res://tests/%s_test.gd" % suite) as GDScript
		if script == null or not script.can_instantiate() or script.new().run(self) != true:
			check(false, "Suite did not finish: " + suite)
	if "--fail-check" in OS.get_cmdline_user_args():
		check(false, "Intentional runner self-test")
	print("%d checks, %d failures" % [checks, failures])
	quit(1 if failures or checks == 0 else 0)


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", message)


func battle() -> BattleSimulation:
	return BattleSimulation.new(ENCOUNTER, PriorityAI.new())


func duel(skill: SkillDefinition) -> BattleSimulation:
	var data := CombatantDefinition.new()
	data.basic_attack = skill
	var encounter := EncounterDefinition.new()
	encounter.party.append(data)
	encounter.enemies.append(data)
	return BattleSimulation.new(encounter, Passive.new())


class Passive extends PriorityAI:
	func choose(_actor: CombatantState, _state: BattleState) -> Choice:
		return null
