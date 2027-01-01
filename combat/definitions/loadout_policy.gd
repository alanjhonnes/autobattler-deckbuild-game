@tool
class_name LoadoutPolicy
extends Resource

@export_range(1, 12) var active_slots := 5

func accepts(count: int) -> bool:
	return active_slots > 0 and count >= 0 and count <= active_slots
