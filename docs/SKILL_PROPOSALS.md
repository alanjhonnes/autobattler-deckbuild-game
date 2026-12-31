# Twelve skills for stance and ailment builds

Design proposal only. All numbers are rank-zero playtest values. The [combat rules](GAME_DESIGN.md#ailments-curses-and-stances) and starter bars stay unchanged.

The central choice is **which action gets the payoff**. A Ranger can take a quick Poison hit or save the first hit for a shot that adds two more stacks. A Warrior can spend double damage on Sweep against a swarm or leave Sweep off the bar to guarantee a single heavy strike.

## Active skills

Costs are energy unless marked adrenaline. Times are in seconds. Each stance costs 5, is instant, has an 18 s cooldown and lasts 6 s plus 0.2 s per rank in the listed attribute unless fixed. Other skills list cost and cooldown in that order. Weapon skills use normal weapon timing. Spells take 0.5 s to cast with 0.35 s aftercast. Only named weapons are required. Each skill takes one active slot and is available through either profession.

### Warrior

| Skill | Type | Effect |
| --- | --- | --- |
| **Coiled Spring** | Stance · Tactics | Gain Guard for 12 plus 1 per Tactics rank on entry. When the stance expires naturally after a fixed 6 s, your next damaging attack skill deals **100% more direct damage**. |
| **Forked Cut** | Sword attack · 6 / 6 s | Hit one enemy for 160% weapon damage and inflict **2 Bleed** for 6 s. If the enemy was already bleeding, inflict **3** instead. |

Coiled Spring trades Berserker's Fury's sustained damage for a delayed strike. Forked Cut gives Lacerate a reason to go first. Strength scales the hit and Tactics scales Bleed.

### Ranger

| Skill | Type | Effect |
| --- | --- | --- |
| **Adder's Patience** | Stance · Wilderness Survival | Your first two landed weapon hits each inflict **1 Poison** for 4 s. A single attack can spend only one use, on its first landed target. Basic attacks count. |
| **Twin Fangs** | Bow attack · 8 / 7 s | Hit one enemy for 125% weapon damage and inflict **2 Poison** for 4 s. If the enemy was already poisoned, also interrupt its current cast or charge. |

Put Venom Dart first to enable the interrupt, or open with Twin Fangs for immediate pressure. The stance's Poison lands after the shot checks for existing Poison. Marksmanship scales the hit and Wilderness Survival scales Poison.

### Sorcerer

| Skill | Type | Effect |
| --- | --- | --- |
| **Bank the Flame** | Instant self buff · 2 / 12 s | Empower your next spell. After it resolves, recover **50% of the energy you paid** for it, rounded down. |
| **Flashover** | Spell · 10 / 7 s | Hit one enemy for 8 and inflict **2 Burn** for 2 s. If the enemy was frozen, remove one Freeze on hit and inflict **3 Burn** instead. |

Fireball returns 6 energy, a net saving of 4 after setup. Ignite returns only 3. Flashover lets the party trade some enemy slowdown for 14 extra damage over two seconds. Fire Mastery scales the hit and Burn.

### Warlock

| Skill | Type | Effect |
| --- | --- | --- |
| **Winter's Debt** | Spell · 8 / 9 s | Hit one enemy for 6 and inflict **2 Freeze** for 3 s. Prefer an enemy without Freeze. |
| **Salt the Wound** | Curse spell · 6 / 10 s | Curse one enemy for 6 s. The next two times a hero inflicts an ailment on it, deal 8 armor-bypassing damage to it. Each skill or basic attack can trigger this only once. |

Winter's Debt slows newly started actions to 64% speed. Use it early. It cannot delay a cast already underway. Salt the Wound rewards two separate applications from any party members, even of the same ailment. Disruption scales the hit and Hexes scales curse damage. Freeze strength stays fixed.

### Paladin

| Skill | Type | Effect |
| --- | --- | --- |
| **Standard Bearer** | Stance · Inspiration | When you enter this stance, give every other living ally Guard for 8. When it ends, give yourself Guard for 12, even if another stance replaced it. |
| **Oathhammer** | Hammer attack · 2 adrenaline / 6 s | Hit one enemy for 200% weapon damage. If this attack was empowered, also stun the enemy for 1 s on hit. |

Standard Bearer lets a manual switch to Iron Resolve bring the self-protection forward. Oathhammer rewards timing the stun with an empowerment. Valor scales the hit. Guard values and stun duration stay fixed.

### Cleric

| Skill | Type | Effect |
| --- | --- | --- |
| **Guiding Light** | Ally spell · 5 / 8 s | Empower another ally's next damaging skill to ignore 40% of enemy armor. Prefer the first living ally in formation with a damaging skill and without Guiding Light. |
| **Grace in Action** | Stance · Devotion | The first two times any party member completes an empowered skill, heal the living ally with the lowest HP percentage for 14. Count each completed skill once. |

Guiding Light gives the Cleric a way to enable Grace in Action or Oathhammer without a second profession. Devotion scales healing. Skip Guiding Light if nobody qualifies. Grace spends a use only when someone is hurt.

## Resolution rules for the prototype

- **Hits and stacks.** A miss or block prevents all listed on-hit effects. Check prior ailments before this hit changes them. Resolve the skill's effects before bonus applications from stances. Each stack has its own timer. Use the existing rank-zero tick rates of 2 Bleed, 3 Poison and 7 Burn per second per stack. Cleanse newest first. Flashover consumes the newest Freeze. Fixed counts keep the number of applications predictable.
- **Triggers.** Count successful applications, including stance Poison. Group them by originating action and cursed target for Salt the Wound. Its damage cannot hit or apply ailments. Reapplying the curse refreshes time without resetting spent uses. Damage ticks never count as hits. Death grants no stance exit reward.
- **Empowerments.** For these examples, each grant lasts 8 s and has one use. Repeating the same grant refreshes it. Different grants can apply together. Basic attacks never spend these grants. Matching grants are spent at action start. Interruptions and cancellations keep the use spent and pay no refund. A completed miss qualifies for the refund. A spell must still be affordable in full. A free spell returns zero. Refunds respect maximum energy and leave Arcane Renewal's record of energy paid intact.
- **Stun.** Interrupt an unfinished attack or cast and prevent new actions, including instant skills, until the stun expires. Only a successful interruption fires interrupt reactions. An action already due on this tick finishes normally.
- **Multiple targets.** Double the combined direct hit including conditional bonuses before protection and armor, once per target. Leave periodic damage unchanged. Resolve Grace once after the whole action, even if two grants were spent or several enemies were hit. Oathhammer checks the grants attached to its own action.
- **Automatic use.** Follow normal bar priority, stance restrictions and target selection unless specified. Skip Bank the Flame while its grant is pending or there is no equipped spell. Skip Coiled Spring without a damaging attack skill. Twin Fangs can fire for damage without a cast to interrupt. For reliable interruption, keep Disrupting Shot on the bar.

## First playtest

Read each bar from highest to lowest priority. Start with enough resources and a single durable enemy, then repeat against the Burrower swarm.

| Build | Priority | What to watch |
| --- | --- | --- |
| Ranger with bow | Adder's Patience → Twin Fangs → Venom Dart | The opener delivers three Poison stacks in one hit, worth 36 over 4 s. It cannot interrupt a clean target. Swap the attacks to test the interrupt. |
| Sorcerer / Warlock | Salt the Wound → Bank the Flame → Winter's Debt → Flashover | Winter's Debt returns 4 energy and triggers one curse payout. Flashover triggers the other and leaves one Freeze if both stacks were still present. Move Bank just above Flashover to return 5 instead. |
| Paladin / Warrior with hammer | Coiled Spring → Oathhammer → Heavy Blow | Watch which attack becomes affordable first after expiry. Add a Cleric with Grace in Action → Guiding Light → Heal. Check that two grants on Oathhammer produce one stun and one heal. |
| Warrior with sword | Coiled Spring → Lacerate → Forked Cut → Sweep | Compare the value of catching Sweep against three enemies with spending the bonus on a single target. Check whether players can tell which hit consumed the bonus. |

Show the grant icon on the pending action and log the action name, stacks gained, actual refund and any triggered heal together. Ask the tester to predict the next empowered action before it starts. If the prediction fails, check bar priority, available resources and cooldown visibility before adjusting damage.

The highest-risk cases are doubled Heavy Blow (624% becomes 1,248% weapon damage), doubled Sweep against groups, and overlapping Freeze from multiple casters. Compare time to first kill and enemy actions completed against the same party using existing skills. Coiled Spring has a fixed duration so investing in Tactics never delays its payoff.

## Feasibility audit

The [authoring guide](CONTENT_AUTHORING.md#conditional-effects-on-a-hit) covers the implemented mechanics. [Nine example graphs](../tests/fixtures/combat_mechanics.gd) exercise them in the [combat suite](../tests/combat_mechanics_test.gd). These examples are test fixtures. No proposed skill has entered the playable catalog. Standard Bearer, Guiding Light and Grace in Action still require ally or party mechanics outside this work.

### Original gaps before implementation

The table and code notes below record the original audit. The decisions above supersede the earlier questions about grant timing and stun.

| Skill | Already supported | Missing for the exact proposal |
| --- | --- | --- |
| Coiled Spring | Scaled Guard as a second self effect, fixed stance lifetime, skill-only Attack + Damage filter and ×2 damage | Let the departing stance respond to its own expiry. Check for a compatible attack on the bar. See grant timing below. |
| Forked Cut | Sword hit and two independent Bleed stacks | A conditional third stack based on Bleed before this hit. A damage bonus condition cannot gate an on-hit status. |
| Adder's Patience | Landed attack trigger, Poison payload, two-use limit | Spend at most one use per activation across targets. Run after the skill's on-hit effects so Twin Fangs cannot enable its own interrupt. |
| Twin Fangs | Bow hit, two Poison stacks, interrupt effect | Gate the interrupt on Poison present before the hit, including when Adder's Patience is active. |
| Bank the Flame | Spell filter, actual energy paid, completion event and capped energy recovery | Refund half the payment on completion for the matching grant. Energy restoration currently scales from adrenaline. A refund-only grant also needs a valid bonus representation and a spell-on-bar AI check. See grant timing below. |
| Flashover | Direct hit and two Burn stacks | Conditionally consume just the newest Freeze and apply a third Burn. DamageEffect consumes every instance of the named status. |
| Winter's Debt | Full hit and two Freeze stacks with a 3 s override | Add a ranking for unfrozen targets. A zero-stack requirement excludes frozen targets entirely, so the caster skips the spell when all are frozen. |
| Salt the Wound | Refreshable curse, target-side status notification, two-use counter | Filter by applied ailment and opposing source, group by action, preserve uses on refresh and deal immediate armor-bypassing damage without another hit. |
| Standard Bearer | Stance entry event, Guard and all-ally targeting separately | Select all other living allies from a self stance. Deliver an exit reaction on both expiry and replacement. |
| Oathhammer | Weapon damage, landed-hit payload and recorded grant matches | Check for any grant on this action and add a timed stun. Interrupt alone cannot prevent actions for 1 s. Define whether stun also cancels an ongoing action before implementation. |
| Guiding Light | Ally grant, skill-only damage filter, 40% penetration and missing-grant check | Exclude self and inspect allies' equipped damaging skills. See grant timing below. |
| Grace in Action | Healing, two-use limits and an action completion event | Observe allied completions, check grant matches once per action, select the most injured living ally and skip spending a use when nobody is hurt. |

### Original constraints

- **Grant timing.** [BattleSimulation.start](../combat/simulation/battle_simulation.gd) spends each matching grant immediately. [The interruption test](../tests/combat_architecture_test.gd) explicitly expects the use to stay spent. Preserve that behavior for existing grants if adding optional reservation. For completion rewards, inspect the action's saved matches on ACTION_RESOLVED. EMPOWERMENT_CONSUMED fires once per grant at start. [EmpowermentDefinition](../combat/definitions/empowerment_definition.gd) requires a nonempty bonus list. [RestoreEnergyEffect](../combat/effects/restore_energy_effect.gd) uses adrenaline paid.
- **Hits and stacks.** [EffectContext.hit](../combat/simulation/effect_context.gd) dispatches HIT_RESOLVED before [HitEffect](../combat/effects/hit_effect.gd) processes on_hit. [ApplyStatusEffect](../combat/effects/apply_status_effect.gd) loops over stack_count, producing separate application events. [TriggeredReaction](../combat/definitions/triggered_reaction.gd) checks current status presence. OTHER_ACTIVATION compares against the action that created the listener, so it cannot group subsequent hits by action.
- **Status lifetime.** [BattleSimulation._tick_statuses](../combat/simulation/battle_simulation.gd) removes the expiring instance before notifying remaining listeners. [CombatantState](../combat/simulation/combatant_state.gd) removes replaced stances directly, resets trigger counters on refresh and removes all matching stacks by ID.
- **Recipients.** [ReactionDispatcher](../combat/simulation/reaction_dispatcher.gd) captures only the supplied units and commits a use before executing payloads. Action completion supplies the actor alone. [TargetRanking](../combat/ai/target_ranking.gd) supports focus and lowest health for AI decisions. Reaction recipients use fixed roles. A [combat condition](../combat/ai/combat_condition_adapter.gd) can exclude targets entirely.

First regression cases for new logic should cover a clean Twin Fangs opener during Adder's Patience, one Sweep hitting three enemies, two grants on one interrupted action, Freeze stacks of different ages, curse refresh after one payout, and stance replacement versus natural expiry.
