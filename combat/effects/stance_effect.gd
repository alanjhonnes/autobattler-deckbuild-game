@tool
extends ApplyStatusEffect

func seconds() -> float:
	return duration_override if duration_override >= 0 else status.duration

func lifetime() -> float:
	return seconds()

func describe() -> String:
	var summary := status.modifier_summary()
	if status.block_from_potency: summary = "%d%% chance to block direct hits" % potency
	if not summary: summary = status.title
	var text := "Stance · %s for %.1fs. Replaces your active stance." % [summary, seconds()]
	if status.reactions and status.description: text += " " + status.description
	return text + formula_text()

func validate() -> PackedStringArray:
	var errors := super.validate()
	if not status or status.category != StatusDefinition.Category.STANCE:
		errors.append("Missing stance status")
	return errors
