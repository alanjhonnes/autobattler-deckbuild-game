extends SceneTree
## Run with --headless --path . --script tools/combat_benchmark.gd
const F = preload("res://tests/fixtures/combat_mechanics.gd")
const Stats = CombatantState.Stats
const Normal = preload("res://content/encounters/mark_and_execute.tres")
const Basic = preload("res://content/skills/basic_attack.tres")

# Godot 4.8, before the status index and stacking policies. Opt in to verify
# identical event order and final state when using this content snapshot.
const BASELINE := {
	"normal": "670c1e22cf8b8be6e1e8629e5cd9ddfe65faeb6ccd6a7c236b346f449a8be4c2",
	"empty": "ad0ce0723be068a4cff8266ccaea4dee32a637a08dc56565ee3867c7602c7339",
	"64": "7db070ab151bb671373485f551993d983ec932219d0919164f57c252d9a6a5cb",
	"256": "1ca2cd69409e4a5f11ae45d9ce650954be08227f69afa0e78db46433a9135865",
	"512": "c90533a8b3a9537962105b515fd552e310b65c47eabeb630cb8712191b3f087b",
	"burst": "b4768ddb07ca703ce23fffb7099051490324a083b9b683ee32d73006e3709380",
	"expiry": "d3d176b5f9ae128af77e19a92603ce95dfa3714b09ae15115c76142b48ff9bf2",
	"multi": "3b8667143dd920be268c4230438f88999fc747ad329e9991947b9721cf722f54",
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
	var steps := 60
	if label == "normal": steps = 10000
	if label in ["expiry","burst","multi"]: steps = 1
	for i in steps:
		var start := Time.get_ticks_usec()
		match label:
			"burst":
				burst.resolve(ctx)
				burst.resolve(ctx)
			"multi": strikes.resolve(ctx)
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
