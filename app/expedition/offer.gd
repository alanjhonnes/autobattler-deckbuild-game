extends RefCounted

## Presentation shared by scouting and the reward picker. All choices still
## come from ExpeditionRun, including the order of the committed roll.
const Run = preload("res://expedition/run.gd")
const Details = preload("res://app/tooltip_content.gd")
const Ink = preload("res://combat/view/ink.gd")

var option: String
var category: String
var title: String
var description: String
var subtitle: String
var symbol: String
var color := Ink.GOLD
var actor: CombatantDefinition
var ability: SkillRule
var info := {}
var verb: String

func _init(game: Run, node: int, choice: String) -> void:
	option = choice
	var kind := choice.get_slice(" ",0)
	var key := choice.get_slice(" ",1)
	match kind:
		"Recruit","Unlock":
			actor = Run.Party.CATALOG.playable()[key]
			title = actor.title
			var names := PackedStringArray()
			for rule in actor.priorities:
				names.append(rule.skill.title)
			description = ", ".join(names)
			if kind == "Unlock":
				category = "Starting hero"
				subtitle = "Available at the start of future expeditions"
				verb = "Unlock"
			else:
				category = "Prisoner rescue" if game.world.sites[node].kind == "Battle" else "Recruit"
				subtitle = "Joins the reserves" if game.party.active.size() >= 3 else "Joins the active party"
				verb = "Recruit"
			info = {"title":title, "kind":category, "body":description, "extra":actor.primary.passive.title+"   ·   "+actor.primary.passive.describe()}
		"Take","Learn":
			ability = game.party.skills[key]
			var skill := ability.skill
			color = skill.visual.tint
			title = skill.title
			category = "Starting skill" if kind == "Learn" else "Skill"
			subtitle = skill.profession.title if skill.profession else "All professions"
			if skill.weapon:
				subtitle += "   ·   " + skill.weapon.title
			description = Details.summary(skill,ability)
			info = Details.describe(skill,null,ability,false)
			if kind == "Learn":
				info.extra = "Available to compatible starting heroes."
				verb = "Unlock"
			else:
				info.extra = _eligible(game,skill)
				verb = "Take"
		"Train":
			var trainer: CombatantDefinition = Run.Party.CATALOG.playable()[key]
			title = key + " training"
			category = "Training"
			symbol = "Battle"
			subtitle = trainer.primary.default_weapon.title
			description = "Select %s as a secondary profession to use its weapons and skills." % key
			verb = "Train"
		"Recover":
			category = "Recovery"
			symbol = "Recover"
			color = Ink.MINT
			title = "Restore the roster"
			subtitle = "Full health and energy"
			description = "Clear cooldowns and reset adrenaline for every hero."
			verb = "Recover"
		"Risk":
			category = "Risk"
			symbol = "Threat"
			color = Ink.ROSE
			title = "Gain 100 XP"
			subtitle = "Lose 40% of current HP"
			description = "Active heroes pay the health cost. The whole roster gains experience."
			verb = "Take the risk"
		"Sanctum":
			category = "Camp"
			symbol = "Camp"
			color = Ink.MINT
			title = "Hidden refuge"
			subtitle = "Recover and regroup"
			description = "Restore the roster and swap active heroes with reserves during this visit."
			verb = "Enter refuge"
		"Complete":
			category = "Legacy"
			symbol = "Legacy"
			title = "Legacy complete"
			subtitle = "All starting options unlocked"
			description = "The Heart has fallen."
			verb = "Finish expedition"

func _eligible(game: Run, skill: SkillDefinition) -> String:
	var names := PackedStringArray()
	var setup := game.party.setup
	for hero in setup.formation:
		var build := setup.builds[hero]
		if not skill.requirement(build.primary,build.secondary,build.equipped):
			names.append(setup.hero_name(hero))
	if names.is_empty():
		return "Requires a different build or recruit."
	return "Compatible with " + ", ".join(names)
