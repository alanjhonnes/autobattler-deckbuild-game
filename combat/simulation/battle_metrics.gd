extends RefCounted

## Fold resolved events once. The meter shares the battle log's event cursor.
class Totals:
	var damage := 0
	var taken := 0
	var healing := 0
	var blocked := 0
	var cleansed := 0
	var interrupts := 0


var heroes: Array[Totals] = []
var team := Totals.new()


func _init(party_size: int) -> void:
	for i in party_size:
		heroes.append(Totals.new())


static func rate(amount: int, tick: int) -> float:
	return float(amount) * BattleState.HZ / tick if tick > 0 else 0.0


func record(event: BattleEvent) -> void:
	var actor := _hero(event.actor_id)
	var target := _hero(event.target_id)
	match event.kind:
		&"hit", &"poison_tick":
			if actor and not target:
				actor.damage += event.amount
				team.damage += event.amount
			if target:
				target.taken += event.amount
				team.taken += event.amount
				# Guard is self-only. Aegis belongs to its caster.
				target.blocked += event.guard_blocked
				team.blocked += event.guard_blocked
				var caster := _hero(event.protection_source)
				if caster:
					var prevented := event.blocked - event.guard_blocked
					caster.blocked += prevented
					team.blocked += prevented
		&"heal":
			if actor and target:
				actor.healing += event.amount
				team.healing += event.amount
		&"cleanse":
			if actor and target:
				actor.cleansed += event.amount
				team.cleansed += event.amount
		&"interrupt":
			if actor and not target:
				actor.interrupts += 1
				team.interrupts += 1


func _hero(id: int) -> Totals:
	return heroes[id] if id >= 0 and id < heroes.size() else null
