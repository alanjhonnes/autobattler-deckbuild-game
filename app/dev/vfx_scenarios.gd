extends RefCounted

## Shared by the Lab and the timed benchmark. No progression or save data.
const Sandbox = preload("res://app/dev/sandbox_setup.gd")
const Setup = preload("res://party/party_setup.gd")
const BASE = preload("res://content/encounters/mark_and_execute.tres")
enum Case { STORM, VOLLEY, FROST, RECOVERY, POWER, MAXIMUM, LIGHTS, IDLE, STANDARD, FIREBALL, RESTART }
const NAMES := ["Fireball Storm", "Arrow Volley", "Frozen Battlefield", "Chain Recovery",
	"Empowered Assault", "Maximum Formation", "Light Saturation", "Idle", "Standard", "Fireball", "Restart"]
var setup := Sandbox.new()
var scenario: Case

class Idle extends PriorityAI:
	func choose(_actor: CombatantState, _state: BattleState) -> Choice:
		return null

func policy() -> PriorityAI:
	return Idle.new() if scenario == Case.IDLE else PriorityAI.new()

func build(index: Case) -> EncounterDefinition:
	scenario = index
	if index >= Case.IDLE:
		var party := Setup.new(BASE)
		party.encounter_index = 1
		party.opening_focus = 1
		if index == Case.FIREBALL:
			party.toggle_manual(&"interrupt")
			party.set_secondary("Cleric","Sorcerer")
			party.set_weapon("Cleric","Staff")
			party.equip("Cleric",&"fireball",0)
		return party.snapshot()
	setup.teams = [[],[]]
	for side in 2:
		for i in (3 if index in [Case.STORM,Case.POWER] else 9):
			var job := "Sorcerer"
			var skill := "fireball"
			match index:
				Case.VOLLEY:
					job = "Ranger"
					skill = ""
				Case.FROST: skill = "frostbolt"
				Case.RECOVERY:
					job = "Paladin"
					skill = "rally"
				Case.MAXIMUM:
					job = ["Warrior","Sorcerer","Ranger","Cleric","Paladin","Warlock"][i%6]
			var member := setup.entry(setup.units[job])
			if index != Case.MAXIMUM:
				member.skills.fill("")
				member.skills[0] = skill
			if index == Case.POWER:
				if side:
					member = setup.entry(setup.units["Warrior"])
					member.skills.fill("")
					member.skills[0] = String(Sandbox.EXAMPLES[1].id)
					member.skills[1] = String(Sandbox.EXAMPLES[2].id)
				else:
					member.skills[0] = String(Sandbox.EXAMPLES[0].id)
					member.skills[1] = skill
			if index == Case.RECOVERY or index == Case.POWER: member.hp = 55
			setup.teams[side].append(member)
	return setup.snapshot()

func prepare(state: BattleState) -> void:
	if scenario >= Case.IDLE: return
	setup.apply(state)
	for unit in state.units:
		if scenario == Case.RECOVERY:
			unit.apply_status(preload("res://content/statuses/poison.tres"),state.party_size if not unit.hostile else 0,3,8)
			unit.apply_status(preload("res://content/statuses/life_flask.tres"),unit.id,18,6)
		if scenario == Case.FROST:
			unit.apply_status(preload("res://content/statuses/freeze.tres"),unit.id)
