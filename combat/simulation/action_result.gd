class_name ActionResult
extends RefCounted

enum Phase { ACTIVE, COMPLETED, CANCELLED, INTERRUPTED }
var phase := Phase.ACTIVE
var damage := 0
var healing := 0
var recipients: Dictionary[int, Recipient] = {}

class Recipient:
	var damage := 0
	var healing := 0
	var hits: Array[HitResult] = []

func recipient(id: int) -> Recipient:
	if not recipients.has(id): recipients[id] = Recipient.new()
	return recipients[id]

func hit(id: int, result: HitResult) -> void:
	var entry := recipient(id)
	entry.hits.append(result)
	entry.damage += result.amount
	damage += result.amount

func heal(id: int, amount: int) -> void:
	recipient(id).healing += amount
	healing += amount
