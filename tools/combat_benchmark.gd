extends SceneTree
## Run with --headless --path . --script tools/combat_benchmark.gd
const F = preload("res://tests/fixtures/combat_mechanics.gd")
const Stats = CombatantState.Stats
const Normal = preload("res://content/encounters/mark_and_execute.tres")
const Basic = preload("res://content/skills/basic_attack.tres")

# Godot 4.8. The normal encounter uses the current 2 DPS Poison rate.
# Reactive cases were captured before extracting the effect resolvers.
const BASELINE := {
	"normal": "d085814197a3c8861a2fe170bc92d52cfdb7b3b38ab2db6a586aa54d6ee0ebd1",
	"empty": "ad0ce0723be068a4cff8266ccaea4dee32a637a08dc56565ee3867c7602c7339",
	"64": "7db070ab151bb671373485f551993d983ec932219d0919164f57c252d9a6a5cb",
	"256": "1ca2cd69409e4a5f11ae45d9ce650954be08227f69afa0e78db46433a9135865",
	"512": "c90533a8b3a9537962105b515fd552e310b65c47eabeb630cb8712191b3f087b",
	"burst": "b4768ddb07ca703ce23fffb7099051490324a083b9b683ee32d73006e3709380",
	"expiry": "d3d176b5f9ae128af77e19a92603ce95dfa3714b09ae15115c76142b48ff9bf2",
	"multi": "3b8667143dd920be268c4230438f88999fc747ad329e9991947b9721cf722f54",
	"listeners": "446fa97d3e1a35434062d9fc1c58d5a0b66c63be83822a915b9fb79d749b9346",
	"nested": "41f32416472559e0569b2efa237b8619a9010280efd0ee4976667e9537d85f19",
	"end_payloads": "4746f9b70e06fd8aff5359d556cf56a255ebb0111a68ae29686b154da7b9062d",
	"merges": "6655a291dc667c04feed7eead54b88e5e8e0038a152e06bdcffdbcd0ac535c3b",
	"rotation": "28cd5c56e71b121cfc77455724602556f81a5eb52660b2b6cd1c0d5696c13cb5",
	"reactive_multi": "d5a2e85fd5f6cfcda17ee51819ce55f3a24d4516ae99e396dcf0cfa67f3bdfd5",
}

class Idle extends PriorityAI:
	func choose(_actor: CombatantState, _state: BattleState) -> Choice:
		return null

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	print(Engine.get_version_info().string," ",OS.get_name()," ",OS.get_processor_name())
	print("case median_us/step p95_us peak_us sorts candidates resolutions formula_scans signature")
	var failed := false
	var verify := "--verify" in OS.get_cmdline_user_args()
	for name in BASELINE:
		var medians := []
		var times := []
		for i in 9:
			var sample := []
			_trial(name,sample)
			if i < 2: continue
			medians.append(float(sample.reduce(func(a,b): return a+b,0))/sample.size())
			times.append_array(sample)
		medians.sort()
		times.sort()
		Stats.sorts = 0
		Stats.candidates = 0
		Stats.resolutions = 0
		Stats.scans = 0
		Stats.profile = true
		var signature := _trial(name,[])
		Stats.profile = false
		if verify and signature != BASELINE[name]:
			printerr("Combat trace mismatch for ",name)
			failed = true
		print("%s %.2f %d %d %d %d %d %d %s" % [name,medians[3],times[ceili(times.size()*0.95)-1],times.back(),Stats.sorts,Stats.candidates,Stats.resolutions,Stats.scans,signature])
	quit(1 if failed else 0)

func _listen(unit: CombatantState, count: int, hook: CombatReaction.Hook, retaliate := false) -> void:
	var data := StatusDefinition.flag(&"reactive")
	data.stacking = StatusDefinition.Stacking.INDEPENDENT
	var rule := TriggeredReaction.new()
	rule.key = &"respond"
	rule.trigger = hook
	rule.side = TriggeredReaction.Side.TARGET
	rule.self_end_only = hook == CombatReaction.Hook.STATUS_ENDED
	if retaliate:
		rule.recipient = TriggeredReaction.Role.ACTOR
		var damage := IndirectDamageEffect.new()
		damage.amount = 2
		rule.effects = [damage]
	else:
		var heal := HealEffect.new()
		heal.amount = 1
		rule.effects = [heal]
	data.reactions = [rule]
	for i in count:
		unit.apply_status(data,unit.id,1,1.0/BattleState.HZ if rule.self_end_only else 10.0)

func _trial(label: String, times: Array) -> String:
	var encounter := EncounterDefinition.new()
	var data := CombatantDefinition.new()
	data.basic_attack = Basic
	data.max_health = 1000000
	encounter.party.append(data)
	encounter.enemies.append(data)
	var sim := BattleSimulation.new(Normal,PriorityAI.new()) if label == "normal" else BattleSimulation.new(encounter,Idle.new())
	var actor := sim.state.units[0]
	var target := sim.state.units[1]
	var ctx := EffectContext.new(0,actor,target,null,sim.events)
	var amount := CombatValue.new()
	amount.field = CombatValue.Field.STACKS
	amount.status = F.Poison
	var number := label.to_int() if label.is_valid_int() else 0
	if label == "expiry": number = 512
	if label == "multi": number = 256
	if number:
		var passive := F.Rule.new()
		passive.key = &"respond"
		passive.side = F.Rule.Side.TARGET
		passive.trigger = F.Hook.DAMAGE_TAKEN
		passive.effects = [HealEffect.new()]
		target.passive_states.append(ReactionState.new(passive))
		for i in number:
			var stack := target.apply_status(F.Freeze if i % 16 == 0 else F.Poison,0,1,1 if label == "expiry" else 10).instance
			stack.elapsed = i % 60
			if label == "expiry": stack.remaining = 1
	var burst := F.stacks(F.Poison,256,1,4)
	var strikes := MultiHitEffect.new()
	strikes.count = 12
	var hit := HitEffect.new()
	var damage := DamageEffect.new()
	var term := FormulaTerm.new()
	term.value = amount
	damage.amount_formula = EffectFormula.new()
	damage.amount_formula.terms = [term]
	hit.hit = damage
	hit.on_hit = [F.stacks(F.Poison,1,1,4)]
	strikes.strike = hit
	var repeat_status: StatusDefinition
	var steps := 1
	if label == "normal": steps = 10000
	elif label == "empty" or label.is_valid_int(): steps = 60
	match label:
		"listeners": _listen(target,512,F.Hook.DAMAGE_TAKEN)
		"nested":
			_listen(target,32,F.Hook.DAMAGE_TAKEN,true)
			_listen(actor,1,F.Hook.DAMAGE_TAKEN)
		"end_payloads":
			target.health -= 128
			_listen(target,128,F.Hook.STATUS_ENDED)
		"reactive_multi":
			_listen(target,32,F.Hook.DAMAGE_TAKEN)
			damage.amount = 50
		"merges","rotation":
			repeat_status = F.Burn.duplicate() as StatusDefinition
			if label == "merges":
				repeat_status.stacking = StatusDefinition.Stacking.ADD_POTENCY
			else:
				repeat_status.max_stacks = 32
				repeat_status.at_limit = StatusDefinition.AtLimit.REFRESH_OLDEST
				for i in 32: target.apply_status(repeat_status,1,1,3)
			steps = 128
	for i in steps:
		var start := Time.get_ticks_usec()
		match label:
			"burst":
				burst.resolve(ctx)
				burst.resolve(ctx)
			"multi","reactive_multi": strikes.resolve(ctx)
			"listeners","nested": ctx.indirect_damage(512)
			"merges","rotation": ctx.apply_status(repeat_status,1+i%7,3)
			_:
				sim.step()
				if number: amount.read(actor,target,ctx)
		times.append(Time.get_ticks_usec()-start)
		if sim.state.outcome: break
	if not Stats.profile: return ""
	var trace := [sim.state.outcome,sim.state.tick]
	for event in sim.events:
		trace.append([event.tick,event.kind,event.actor_id,event.target_id,event.amount,event.status_id,event.skill_id,event.application_version,event.applied,event.refreshed,event.lethal])
	for unit in sim.state.units:
		trace.append([unit.health,unit.energy,unit.adrenaline])
		for slot in unit.loadout.slots: trace.append(slot.work_remaining)
		for state in unit.passive_states: trace.append([state.activations,state.remaining])
		for status in unit.statuses: trace.append([status.source_id,status.snapshot(status.source_hero)])
	return JSON.stringify(trace,"",true,true).sha256_text()
