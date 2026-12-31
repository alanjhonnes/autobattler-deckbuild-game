@tool
class_name SkillTypeRegistry
extends RefCounted

# Append only. Resource flags use bit positions, checkpoints use stable names.
const IDS: Array[StringName] = [
	&"attack", &"spell", &"stance", &"shout", &"signet", &"sigil", &"enhancement",
	&"imbuement", &"curse", &"enchantment", &"flash_enchantment", &"seal", &"buff"
]
const LASTING := [&"stance", &"sigil", &"enhancement", &"imbuement", &"curse", &"enchantment", &"flash_enchantment", &"buff"]
const PARENTS := {
	&"imbuement": [&"spell", &"enhancement"],
	&"flash_enchantment": [&"enchantment"],
	&"enchantment": [&"spell"],
	&"seal": [&"spell"]
}

static func bit(kind: StringName) -> int:
	var index := IDS.find(kind)
	return 0 if index < 0 else 1 << index

static func selected(mask: int) -> Array[StringName]:
	var result: Array[StringName] = []
	for i in IDS.size():
		if mask & (1 << i): result.append(IDS[i])
	return result

static func resolve(mask: int) -> Array[StringName]:
	var result := selected(mask)
	var i := 0
	while i < result.size():
		for parent in PARENTS.get(result[i], []):
			if parent not in result: result.append(parent)
		i += 1
	return result

static func labels(mask: int, inherited_only := false) -> String:
	var names := PackedStringArray()
	for kind in resolve(mask):
		if not inherited_only or kind not in selected(mask): names.append(String(kind).capitalize())
	return ", ".join(names)

static func validate(skill: SkillDefinition) -> PackedStringArray:
	var errors := PackedStringArray()
	var types := resolve(skill.type_flags)
	if skill.type_flags >> IDS.size(): errors.append("Unknown skill type")
	for tag in skill.tags:
		if tag in IDS: errors.append("Use the type picker for " + String(tag))
	var flash := &"flash_enchantment" in types
	if &"spell" in types and skill.energy_cost <= 0 and not skill.energy_cost_parameter.formula:
		errors.append("Spells require energy")
	if (&"spell" in types and not flash or &"enhancement" in types) and skill.timing != SkillDefinition.Timing.CAST:
		errors.append("This type requires cast timing")
	if (flash or &"shout" in types) and skill.timing != SkillDefinition.Timing.INSTANT:
		errors.append("Flash Enchantments and Shouts must be instant")
	if flash and (not skill.targets_ally or not skill.targeting or skill.targeting.pattern != TargetSelector.Pattern.SELF):
		errors.append("Flash Enchantments must target self")
	if &"signet" in types and (skill.energy_cost or skill.adrenaline_cost or skill.energy_cost_parameter.formula or skill.adrenaline_cost_parameter.formula):
		errors.append("Signets cannot cost resources")
	var categories := []
	var empowers_spells := false
	for effect in skill.all_effects():
		if effect is ApplyStatusEffect and effect.status:
			var status: StatusDefinition = effect.status
			var duration: float = effect.lifetime()
			if duration < 0: duration = status.duration
			if duration > 0 or effect.duration_parameter.formula:
				categories.append(status.category)
			if status is EmpowermentDefinition:
				for tag in status.required_tags:
					if &"spell" in resolve(bit(tag)): empowers_spells = true
	if &"stance" in types and StatusDefinition.Category.STANCE not in categories:
		errors.append("Stance requires a stance effect")
	if &"sigil" in types and not empowers_spells:
		errors.append("Sigil requires a Spell empowerment")
	if &"curse" in types and (skill.targets_ally or StatusDefinition.Category.CURSE not in categories):
		errors.append("Curse requires an enemy curse effect")
	if (&"buff" in types or &"enchantment" in types or &"enhancement" in types) and StatusDefinition.Category.BUFF not in categories:
		errors.append("Expected a timed beneficial status")
	if &"buff" in types and &"spell" in types: errors.append("Buffs are nonmagical")
	return errors
