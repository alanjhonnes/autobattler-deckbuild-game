class_name HitResult
extends RefCounted

var base := 0
var bonus := 0
var armor_prevented := 0
var overkill := 0
var protection_source := -1
var guard_used := false
var guard_blocked := 0
var lethal := false
var landed := true
var missed := false
var chance_block := false
var amount := 0
var blocked := 0
var mitigations: Array[Dictionary] = []
## Per recipient, before any hit attempt or reaction can change the stacks.
var prior_counts: Dictionary[StringName, int] = {}

func raw_damage() -> int:
	return maxi(0, base + bonus)
