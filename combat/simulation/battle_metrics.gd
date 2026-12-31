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
		BattleEvent.HIT, BattleEvent.PERIODIC_DAMAGE, BattleEvent.INDIRECT_DAMAGE:
			if not target and event.periodic_weights.size() > 1:
				_record_periodic(event)
			elif actor and not target:
				actor.damage += event.amount
				team.damage += event.amount
			if target:
				target.taken += event.amount
				team.taken += event.amount
				for mitigation in event.mitigations:
					var caster := _hero(int(mitigation.source_id))
					if caster:
						caster.blocked += int(mitigation.amount)
						team.blocked += int(mitigation.amount)
		BattleEvent.HEAL:
			if actor and target:
				actor.healing += event.amount
				team.healing += event.amount
		BattleEvent.CLEANSE:
			if actor and target:
				actor.cleansed += event.amount
				team.cleansed += event.amount
		BattleEvent.INTERRUPT:
			if actor and not target:
				actor.interrupts += 1
				team.interrupts += 1


func _record_periodic(event: BattleEvent) -> void:
	# Round cumulative shares so credited damage always sums to actual HP lost.
	var total := 0
	for weight in event.periodic_weights.values(): total += weight
	if total <= 0: return
	var running := 0
	var credited := 0
	for id in event.periodic_weights:
		running += event.periodic_weights[id]
		var through := roundi(float(event.amount) * running / total)
		var hero := _hero(id)
		if hero:
			hero.damage += through - credited
			team.damage += through - credited
		credited = through


func _hero(id: int) -> Totals:
	return heroes[id] if id >= 0 and id < heroes.size() else null
