extends RefCounted

const Base = preload("res://tests/combat_mechanics_test.gd")
# Attribute, cooldown at zero, scaled bindings [base, per rank] in preview order.
const CASES := {
	"hold_the_line":["Tactics",10,[20,2]],
	"signet_of_vigor":["Strength",25,[35,2]],
	"sharpen_blade":["Strength",20,[5,0.5]],
	"apply_poison":["Wilderness Survival",22,[4,0.2]],
	"aim_for_the_eyes":["Marksmanship",12,[20,1.5]],
	"signet_of_the_hunt":["Marksmanship",20,[3,0.2]],
	"signet_of_mercy":["Devotion",25,[30,2]],
	"sigil_of_compassion":["Devotion",12,[50,2.5]],
	"radiant_weapon":["Protection",20,[4,0.3]],
	"fear_no_evil":["Inspiration",18,[5,0.15],[10,1]],
	"signet_of_retribution":["Valor",20,[25,1.5],[10,0.5]],
	"consecrated_weapon":["Valor",20,[6,0.4],[2,0.15]],
	"sigil_of_amplification":["Channeling",10,[50,2.5]],
	"sigil_of_celerity":["Channeling",15,[50,2.5]],
	"flame_weapon":["Fire Mastery",22,[4,0.2],[3,0.05]],
	"signet_of_disruption":["Disruption",22,[22,-0.4],[5,0.25]],
	"sigil_of_torment":["Hexes",12,[75,3.75]],
	"vampiric_weapon":["Hexes",20,[5,0.25]]
}

func ranked(key: String, rank: int) -> SkillDefinition:
	var skill: SkillDefinition = load("res://content/skills/" + key + ".tres")
	return skill.prepared({CASES[key][0]:rank})

func run(t) -> bool:
	for key in CASES:
		var spec: Array = CASES[key]
		var original := ranked(key,0)
		var bindings := original.bindings().filter(func(v): return v.rule != null)
		t.check(bindings.size() == spec.size()-2,key + " binding count")
		for rank in [1,4,5,9,10,14,15,19,20]:
			var skill := ranked(key,rank)
			var actual := skill.bindings().filter(func(v): return v.rule != null)
			var cooldown: float = spec[1] - (0.4 * rank if key == "signet_of_disruption" else 0.0)
			t.check(is_equal_approx(skill.cooldown,cooldown),key + " cooldown")
			for i in bindings.size():
				var expected: float = spec[i+2][0] + spec[i+2][1] * rank
				if key == "signet_of_the_hunt": expected = floorf(expected)
				elif bindings[i].unit == 0: expected = roundf(expected)
				var preview: float = bindings[i].at_ranks({spec[0]:rank})
				t.check(is_equal_approx(preview,expected) and is_equal_approx(actual[i].base,expected),"%s rank %d expected %s got %s" % [key,rank,expected,actual[i].base])
		var build := preload("res://party/profession_build.gd").new(original.profession)
		build.ranks[spec[0]] = 20
		var stats := CombatantState.Stats.new(CombatantDefinition.new(),[])
		var preview := preload("res://app/story/build_preview.gd").new(original,build,stats)
		t.check(preview.description.find("{0}") < 0 and "[url=" in preview.description,key + " preview " + preview.description)
		for i in bindings.size():
			t.check(is_equal_approx(bindings[i].parameter.base,spec[i+2][0]),key + " base unchanged")
	_combat(t)
	return true

func _combat(t) -> void:
	var shout := ranked("hold_the_line",20)
	var sim := Base.new()._fight(t,[shout,ranked("sigil_of_compassion",20),preload("res://content/skills/heal.tres")])
	var hero := sim.state.units[0]
	var armor := hero.stats.get_value(CombatStat.Type.ARMOR)
	hero.adrenaline = 2
	sim.start(hero,hero.loadout.slots[0],hero)
	t.check(hero.stats.get_value(CombatStat.Type.ARMOR) == armor + 60,"ranked armor")
	t.check("60 armor" in shout.effects[0].describe(),"prepared description")
	var active := hero.status_index.first(&"hold_the_line")
	var restored := StatusInstance.from_snapshot(JSON.parse_string(JSON.stringify(active.snapshot("hero"))),preload("res://content/statuses/hold_the_line.tres"),-1)
	t.check(restored.definition.stat_modifiers[0].value == 60,"restore armor from caster ranks")
	hero.health = 40
	sim.start(hero,hero.loadout.slots[1],hero)
	sim.start(hero,hero.loadout.slots[2],hero)
	sim.advance(0.8)
	t.check(hero.health == 100,"ranked Sigil doubles direct healing")

	sim = Base.new()._fight(t,[ranked("sigil_of_amplification",20),ranked("sigil_of_torment",20),
		ranked("sigil_of_celerity",20),preload("res://content/skills/withering_hex.tres")])
	hero = sim.state.units[0]
	var foe := sim.state.units[1]
	for i in 3: t.check(sim.start(hero,hero.loadout.slots[i],hero),"apply ranked Sigil")
	var spell := hero.loadout.slots[3]
	t.check(is_equal_approx(ActionRules.preview(hero,spell).duration,0.35),"double cast speed")
	sim.start(hero,spell,foe)
	sim.advance(0.5)
	var curse := foe.status_index.first(&"WitheringHex")
	t.check(curse.potency == 10 and curse.duration_ticks == BattleState.ticks(12.5),"ranked Sigils combine")
	sim = Base.new()._fight(t,[ranked("apply_poison",20),ranked("flame_weapon",20),
		preload("res://content/skills/blinding_shot.tres")])
	hero = sim.state.units[0]
	foe = sim.state.units[1]
	for i in 2:
		sim.start(hero,hero.loadout.slots[i],hero)
		sim.advance(1.6)
	sim.start(hero,hero.loadout.slots[2],foe)
	sim.advance(0.6)
	var ailments := foe.in_category(StatusDefinition.Category.AILMENT)
	t.check(ailments.size() == 3 and ailments[1].duration_ticks == BattleState.ticks(8) and ailments[1].potency == 3,"only Poison duration scales")
	t.check(ailments[2].potency == 8 and ailments[2].duration_ticks == BattleState.ticks(4),"Burn scales both axes")
	sim = Base.new()._fight(t,[ranked("signet_of_disruption",20)])
	hero = sim.state.units[0]
	foe = sim.state.units[1]
	hero.energy = 0
	sim.start(foe,foe.loadout.slots[0],hero)
	sim.start(hero,hero.loadout.slots[0],foe)
	sim.advance(0.25)
	t.check(hero.energy == 10 and hero.loadout.slots[0].remaining == BattleState.ticks(14),"ranked interrupt cooldown and refund")
	sim = Base.new()._fight(t,[ranked("signet_of_retribution",20)])
	hero = sim.state.units[0]
	foe = sim.state.units[1]
	hero.health = 100
	sim.start(hero,hero.loadout.slots[0],foe)
	sim.advance(1.5)
	t.check(foe.health == 75,"55 damage plus 20 per injured ally")
