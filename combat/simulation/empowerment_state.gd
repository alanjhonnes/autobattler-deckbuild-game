class_name EmpowermentState
extends StatusInstance

var uses: int
var bonuses: Array[EmpowermentModifier] = []

func replenish() -> void:
	var grant := definition as EmpowermentDefinition
	uses = grant.uses
	bonuses.clear()
	for modifier in grant.bonuses:
		bonuses.append(modifier.duplicate() as EmpowermentModifier)

func snapshot(source: String, between_fights := false) -> Dictionary:
	var data := super.snapshot(source,between_fights)
	data.uses = uses
	data.bonuses = []
	for bonus in bonuses:
		data.bonuses.append([bonus.stat,bonus.operation,bonus.value])
	return data

func load_bonuses(data: Dictionary) -> void:
	uses = int(data.uses)
	bonuses.clear()
	for entry in data.bonuses:
		var bonus := EmpowermentModifier.new()
		bonus.stat = int(entry[0])
		bonus.operation = int(entry[1])
		bonus.value = entry[2]
		bonuses.append(bonus)
