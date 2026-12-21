class_name EncounterDefinition
extends Resource

@export var level_offset := 0
var enemy_level := 1
var opening_focus := -1
@export var title := "Hollow Crossing"
@export_multiline var scouting := "Nightfall hits the front for {charge}.\nInterrupt its 4.5s wind-up.\nVenom Strike inflicts Poison."

func preview(at_level: int) -> String:
	if not scouting.contains("{charge}"):
		return scouting
	var table = preload("res://content/progression.tres")
	var multiplier: float = table.damage_factor(clampi(at_level + level_offset,1,20))
	for enemy in enemies:
		for rule in enemy.priorities:
			for effect in rule.skill.effects:
				if effect is DamageEffect and not effect.use_attack:
					return scouting.format({"charge":roundi(effect.amount * multiplier)})
	return scouting


func enemy_name(index: int) -> String:
	var enemy := enemies[index]
	if enemies.count(enemy) == 1:
		return enemy.title
	return enemy.title + " " + str(enemies.slice(0,index+1).count(enemy))


## Slot order is front first, followed by the rear slots.
@export var party: Array[CombatantDefinition] = []
@export var enemies: Array[CombatantDefinition] = []
