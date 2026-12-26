extends Resource

enum Mechanic { ENDURANCE, OPENING_SHOT, BLESSING, HOLD_THE_LINE, AFTERGLOW, SOUL_TITHE }

@export var id: StringName
@export var title: String
@export var mechanic := Mechanic.ENDURANCE
@export var amount := 0

func describe() -> String:
	match mechanic:
		Mechanic.ENDURANCE: return "Restore %d energy per adrenaline spent when a skill resolves. Interrupted skills give nothing." % amount
		Mechanic.OPENING_SHOT: return "Successfully interrupting an enemy applies Mark for your party to exploit."
		Mechanic.BLESSING: return "Each buff you apply or refresh heals its recipient for %d HP." % amount
		Mechanic.HOLD_THE_LINE: return "Entering a stance grants Guard against %d damage on the next hit. Keeps stronger Guard." % amount
		Mechanic.AFTERGLOW: return "When your stance expires naturally, advance all other cooldowns by %d seconds." % amount
		Mechanic.SOUL_TITHE: return "Your damaging direct hits against cursed enemies restore %d HP to you." % amount
	return ""

func valid() -> bool:
	return not id.is_empty() and not title.is_empty() and not describe().is_empty() and (mechanic == Mechanic.OPENING_SHOT or amount > 0)
