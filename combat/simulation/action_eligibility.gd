class_name ActionEligibility
extends RefCounted

enum Failure { NONE, INVALID, DEFEATED, BUSY, COOLDOWN, TARGET, REQUIREMENT, ENERGY, ADRENALINE, AFTERCAST }
var failure := Failure.NONE
var reason := ""
var anchor: CombatantState
var recipients: Array[int] = []
var energy := 0
var adrenaline := 0
var duration := 0.0
var modifiers: ActionExecutionModifiers
var tags: Array[StringName] = []

func reject(message: String, code := Failure.INVALID) -> ActionEligibility:
	failure = code
	reason = message
	return self

func allowed() -> bool:
	return failure == Failure.NONE
