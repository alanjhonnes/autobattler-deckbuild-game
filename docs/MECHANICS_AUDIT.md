# Skills, attributes, and unit stats audit

Current weapon tuning includes the Expedition starter healing skills.

## Profession stats and growth

These are the six playable unit templates. Profession resources themselves hold identity, attributes, and weapon access; the corresponding unit resources hold base stats.

| Primary profession | HP L1 | HP L10 | HP L20 | Max energy (all levels) | Default weapon | Basic attack time | Attributes | Armor | Energy/s |
| --- | ---: | ---: | ---: | ---: | --- | ---: | --- | ---: | ---: |
| Warrior | 190 | 550 | 950 | 50 | Two-handed sword | 1.60 s | Strength, Tactics | 90 | 2 |
| Ranger | 125 | 485 | 885 | 50 | Bow | 1.30 s | Marksmanship, Wilderness Survival | 70 | 3 |
| Cleric | 140 | 500 | 900 | 65 | Scepter | 1.35 s | Devotion, Protection | 50 | 4 |
| Paladin | 175 | 535 | 935 | 55 | Two-handed hammer | 1.80 s | Valor, Inspiration | 100 | 2 |
| Sorcerer | 110 | 470 | 870 | 80 | Staff | 1.50 s | Fire Mastery, Channeling | 50 | 4 |
| Warlock | 130 | 490 | 890 | 70 | Wand | 1.25 s | Hexes, Disruption | 50 | 4 |

Shared by every playable profession:

- Maximum HP = base HP + `40 × (level − 1)`.
- Basic attacks deal 100% of weapon damage at every level. Sword 20, hammer 22, bow 15, staff 16, wand 13, scepter 12, unarmed 8.
- Armor and energy regeneration follow the primary profession at every level.
- Maximum adrenaline = **3**; starts at **0** in a fresh battle state.
- Attack speed and cast speed = **1.0**, with no automatic growth.
- The attack stat comes from the equipped weapon.
- Energy capacity, regeneration, adrenaline capacity, attack/cast speed, and weapon attack time do not increase with level.
- Attribute ranks start unallocated; level gives a point budget, not automatic attribute ranks.
- Weapons supply damage, timing and eligibility. Bow, scepter, staff, and wand are flagged ranged; sword and hammer are melee. There is no distance-based range check in combat targeting.

Sources: [unit templates](../content/units/), [weapons](../content/weapons/), [unit schema](../combat/definitions/combatant_definition.gd), [build configuration](../party/profession_build.gd), [basic attack](../content/skills/basic_attack.tres).

## Progression and attribute investment

Levels cap at **20**. Each unit has its own budget, shared between its primary and secondary attributes. A secondary grants attributes, eligible skills, and weapon choices; it does not add its base HP, energy, or growth. Each profession currently grants one weapon. Compatible skills accept the profession in either slot. There are no minimum attribute-rank equip requirements.

| Level | Adventure cumulative XP | Total attribute points |
| ---: | ---: | ---: |
| 1 | 0 | 13 |
| 2 | 2,000 | 20 |
| 3 | 4,600 | 27 |
| 4 | 7,800 | 40 |
| 5 | 11,600 | 47 |
| 6 | 16,000 | 60 |
| 7 | 21,000 | 67 |
| 8 | 26,600 | 80 |
| 9 | 32,800 | 87 |
| 10 | 39,600 | 100 |
| 11 | 47,000 | 107 |
| 12 | 55,000 | 120 |
| 13 | 63,600 | 127 |
| 14 | 72,800 | 140 |
| 15 | 82,600 | 147 |
| 16 | 93,000 | 160 |
| 17 | 104,000 | 167 |
| 18 | 115,600 | 180 |
| 19 | 127,800 | 187 |
| 20 | 140,600 | 200 |

Rank cap is 20. Purchasing ranks 1–4 costs 3 points each; 5–8 costs 4; 9–12 costs 5; 13–16 costs 6; 17–20 costs 7. Cumulative costs at ranks 4/8/12/16/20 are 12/28/48/72/100. Refunds return the original point costs. Primary changes preserve still-available attributes; replacing a secondary removes its outgoing ranks. The build model supports one-rank increments/decrements.

Magnitude formula: `round(base × max(minimum, 1 + gain × weighted_ranks))`. Default gain is **0.10**, minimum 0, integer rounding enabled. Consequently rank 10 doubles a magnitude and rank 20 triples it. Growth is a percentage of the original base, not compounding. Small base values have rounding plateaus.

Authored timing scaling uses `base × max(0.7, 1 − 0.015 × rank)`, without integer rounding: rank 20 reduces the specified time by 30%. Costs and aftercast are fixed. Stance duration scales separately. Quick Strike weights Strength and Marksmanship at 0.5 each; all other current scaling rules use one attribute at weight 1.

Two modes use the same stat and attribute-budget growth but different XP/resource rules:

| Rule | Adventure | Expedition |
| --- | --- | --- |
| Level schedule | One level per four wins, using the XP table above | `min(20, 1 + floor(XP / 100))` |
| Victory XP | Quarter of scheduled level gap per fight | Battle 100, Elite 150, Boss 200 |
| Current HP on level gain | Living heroes gain 40 per level; defeated heroes stay down | Victory adds growth to living heroes and restores all deployed heroes to at least ceil(20% max HP); recorded reserves also receive the floor/growth |
| Between battles | Carry HP, energy, adrenaline, cooldowns | Carry HP, energy, adrenaline, cooldowns |
| Rest | Scheduled camps | Camp/recovery rewards clear saved vitals/timers, so next deployment starts fresh |
| Active party effects | Carry remaining timers and uses between fights | Carry remaining timers and uses until rest |

Energy regeneration and cooldowns advance during combat only. Adventure runs for 80 fights and camps every 10 victories before the end, with an additional camp after victory 76. The Adventure regression test verifies this schedule.

Sources: [progression resource](../content/progression.tres), [progression logic](../party/progression.gd), [attribute formula](../combat/definitions/attribute_scaling.gd), [Adventure](../party/adventure.gd), [Expedition party](../expedition/party.gd), [Expedition rewards](../expedition/run.gd).

## Complete skill inventory

There are **41 skill definitions**, **35 collectible skills**, **19 status definitions**, **6 professions**, and **11 unit templates** in the current catalog. Values below are untuned, before enemy scaling or mitigation.

Notation: E = energy, A = adrenaline; W = equipped weapon attack time. Weapon activation takes `W / (weapon_speed × attack_speed)`; casts take `cast_time / cast_speed`. Instant activation is zero time. All times are seconds. Omitted cooldown/aftercast/cost values are zero. All single offensive targets are any living foe unless stated otherwise. Magnitude attributes use the +10%-of-base rule; timing attributes use the −1.5% rule described above.

| Skill | Eligibility / target | Activation | Cost | Cooldown / aftercast | Effect and attribute scaling |
| --- | --- | --- | --- | --- | --- |
| Attack | Universal; one foe | W | — | 0 / 0 | 100% weapon damage at all levels |
| Mark | Shared; one foe | Cast 0.65 | 12E | 12 / 0.65 | Apply Mark; Marksmanship reduces cast time |
| Keen Strike | Shared; one foe | W / 1.3 | 8E | 5 / 0 | 100% weapon damage (Marksmanship), +115% if marked (Tactics); preserves Mark |
| Quick Strike | Shared; one foe | W / 2 | 6E | 3 / 0 | 85% weapon damage, effective rank = 0.5 Strength + 0.5 Marksmanship |
| Heavy Blow | Shared; one foe | W / 0.85 | 2A | 4 / 0 | 260% weapon damage (Strength) |
| Lacerate | Warrior, one foe | W | 6E | 4 / 0 | 100% weapon damage (Strength) plus Bleed for 2/s over 8s on hit (Tactics) |
| Execute | Warrior + sword; one foe | W / 1.28 | 1A | 1.5 / 0.4 | 130% weapon damage (Strength), +150% if marked (Tactics); consumes Mark |
| Sweep | Warrior + sword; all foes | W | 8E | 3 / 0.25 | 120% weapon damage per foe (Strength) |
| Brace | Warrior; self | Instant | 4E | 3 / 0 | Guard blocks up to 12 from next direct hit (Tactics) |
| Lion's Fortitude | Warrior; self | Instant | 3A | 10 / 0 | Heal 30 (Strength) |
| Disrupting Shot | Ranger + bow; one foe | W / 1.6 | 9E | 8 / 0.45 | Interrupt only, no damage; Wilderness Survival reduces cooldown |
| Blinding Shot | Ranger, one foe | Cast 0.5 | 6E | 4 / 0.35 | 10 damage (Marksmanship) plus Blind for 5s on hit |
| Venom Dart | Ranger; one foe | Cast 0.5 | 6E | 5 / 0.35 | 12 damage (Marksmanship); on landed hit against surviving target add Poison 10/s for 5s (Wilderness Survival scales stacks) |
| Life Flask | Ranger; self | Instant | 5E | 12 / 0 | Heal total 40 over 8 one-second ticks (Wilderness Survival) |
| Heal | Cleric; one ally | Cast 0.65 | 9E | 3 / 0.3 | Restore 30 HP (Devotion) |
| Purify | Cleric; one ally | Cast 0.35 | 6E | 4 / 0.3 | Remove up to 2 newest ailment stacks (Protection) |
| Aegis | Cleric; one ally | Cast 0.55 | 10E | 9 / 0.3 | Block up to 6 per direct hit for 6s (Protection) |
| Hammerfall | Paladin + hammer; one foe | W | 6E | 7 / 0 | Interrupt, then 110% weapon damage (Valor); Inspiration reduces cooldown |
| Rally | Paladin; all allies | Cast 1 | 14E | 8 / 0.35 | Heal each living ally 18 (Valor); Inspiration reduces cast time |
| Sacred Ward | Paladin; one ally | Cast 0.8 | 10E | 8 / 0.35 | Block up to 4 per direct hit for 5s (Valor); Inspiration reduces cooldown |
| Replenishing Strike | Paladin; one foe | W | 5E | 5 / 0 | 100% weapon damage, independent of basic-attack riders. Heals self 10 (Valor) if it deals positive damage, including killing blows |
| Ignite | Sorcerer, one foe | Cast 0.5 | 6E | 4 / 0.35 | 10 damage plus Burn for 7/s over 2s on hit (both Fire Mastery) |
| Frostbolt | Sorcerer, one foe | Cast 0.5 | 6E | 4 / 0.35 | 10 damage (Channeling) plus Freeze for 5s on hit |
| Fireball | Sorcerer; all foes | Cast 1.25 | 12E | 6 / 0.35 | 25 damage per foe (Fire Mastery); Channeling reduces cast time |
| Flame Lance | Sorcerer + staff; one foe | Cast 0.9 | 8E | 4 / 0.35 | 32 damage (Fire Mastery); Channeling reduces cast time |
| Arcane Barrier | Sorcerer; all allies | Cast 1.2 | 16E | 10 / 0.35 | Block up to 3 per direct hit for 4s (Channeling) |
| Arcane Renewal | Sorcerer; self | Instant | 5E | 12 / 0 | For 8s, heal for 50% of energy spent on subsequent successfully resolved skills (Channeling raises percentage, +5 percentage points/rank); once per action, excludes itself/free actions |
| Silence | Warlock; one foe | Cast 0.4 | 8E | 7 / 0.35 | Interrupt, then 14 damage (Hexes); Disruption reduces cooldown; no persistent silence status |
| Withering Hex | Warlock; one foe | Cast 0.7 | 8E | 6 / 0.35 | Refreshing curse, 5 damage/s for 5s (Hexes); Disruption reduces cooldown |
| Life Drain | Warlock; one foe | Cast 1 | 10E | 5 / 0.35 | 24 damage (Hexes); heal self for rounded 50% of actual HP damage; Disruption reduces cooldown |
| Strike (`raid`) | Unrestricted; used by enemies; one foe | W | — | 0 / 0 | Damage from raw attack stat |
| Toxic Bite | Unrestricted; used by enemies; one foe | W | — | 8 / 0 | Raw attack damage; on landed hit against surviving target add Poison 10/s for 5s |
| Venom Strike | Unrestricted; used by enemies; one foe | W | — | 8 / 0 | 100% weapon damage; on landed hit against surviving target add Poison 10/s for 5s |
| Nightfall (`charged_attack`) | Unrestricted; used by enemies; one foe | Cast 4.5 | 14E | 9.5 / 1.25 | 55 damage |
| Barrage | Unrestricted; used by enemies; all rear foes | Cast 4 | — | 9 / 1 | 48 damage per rear target |

The six non-collectible definitions are Attack, Strike, Toxic Bite, Venom Strike, Nightfall, and Barrage. Unrestricted enemy definitions have no profession gate but are not offered in the player collectible pool.

Sources: [skill resources](../content/skills/), [catalog](../content/catalog.tres), [effect implementations](../combat/effects/), [skill schema](../combat/definitions/skill_definition.gd).

### Passive slot

Each unit has one optional passive outside the active bar. Only the primary profession qualifies. Practice and Adventure start new parties with passives equipped. In Expeditions the first boss awards the starter's copy, while each recruit brings an equipped copy. Selecting another hero's copy transfers it and frees their slot. A second eligible hero needs a second copy to use the same passive simultaneously.

| Primary | Passive | Trigger and effect |
|---|---|---|
| Warrior | Warrior's Endurance | On completed actions, recover 3 energy per adrenaline spent. Interruptions and cancellations give nothing. |
| Ranger | Opening Shot | A successful enemy interrupt applies Mark if absent. An ally can exploit or consume it. |
| Cleric | Cleric's Blessing | Each successful buff application or refresh heals that recipient for 6 HP, capped at maximum health. |
| Paladin | Hold the Line | Entering a stance grants 16 Guard for the next damaging direct hit. A stronger Guard stays in place. |
| Sorcerer | Afterglow | Natural stance expiry advances every other binding by 2 seconds of work, including a second copy of the same stance. Replacement, defeat and battle cleanup do not trigger it. |
| Warlock | Soul Tithe | Each damaging direct hit against a cursed enemy restores 4 HP to the attacker. Periodic damage does not trigger it. |

### Trigger limits and next-skill bonuses

All six standard passives have zero internal cooldown and unlimited activations. A limited trigger spends one use after its conditions match and before any payload executes. Multiple payloads still count as one activation. Healing at full HP counts. Trigger cooldowns follow the 60 Hz combat clock, independent of skill recharge bonuses. Status refresh starts fresh counters per stack. Carried statuses retain counters and remaining cooldowns. Passive counters reset at each battle.

An empowerment can match active skills, basic attacks or both. All required tags must match and any excluded tag disqualifies an action. A matching activation spends one use at payment, even if later interrupted or cancelled. Preview, queue, rejection and expiration spend nothing. A single charge covers every direct hit and recipient of the activation. Reapplying the same grant replaces the remaining duration and uses. Different grants combine. A duration of zero has no time limit.

**Sandbox demonstrations** are available in the Battle Sandbox preset picker and the skill selector. They stay outside the collectible catalog, discovery and rewards.

| Preset | What to observe |
| --- | --- |
| Focused Casting | For 10 seconds the next damaging spell costs 2 less energy and deals 20% more damage. Rank-zero Fireball spends 10 energy and deals 30 damage to each of three unarmored enemies. |
| Prepared Strikes + Recovery | The next three basic attacks deal 25% more damage. Measured Recovery lasts 20 seconds and restores 4 HP per damaging direct hit, with a two-second cooldown and a two-activation limit. |

The VFX Lab's **Combat simulation** mode starts the selected skill through the normal rules and runs the status clock. The other modes remain available for isolated art previews.

The Lab also runs seven repeatable stress presets with the normal simulation. Diagnostics can isolate a component or hide ambient art, projectiles, lights, overlays and combat art. Display budgets never reduce the number of simulated hits or change their costs. At the default limits the 9v9 Fireball preset retains all 162 paths, uses at most 12 full trails and selects at most eight paired lights. A crowded contact frame keeps up to one detailed burst per anchor, with inexpensive flashes for the remaining contacts. The result log and popup amounts remain separate. See [performance measurements and caveats](VFX_PERFORMANCE.md).

### Profession stances

Each stance occupies one regular active slot. It requires its profession in either slot and accepts any weapon. Stances are instant, self-targeted and cost 5 energy with an 18-second cooldown and no aftercast. Duration is 6 seconds plus 0.2 seconds per rank, reaching 10 seconds at rank 20.

| Profession | Stance | Effect | Duration attribute |
| --- | --- | --- | --- |
| Warrior | Berserker's Fury | +30% weapon damage | Strength |
| Ranger | Hunter's Fury | +33% attack speed | Marksmanship |
| Cleric | Divine Protection | 35% chance to block a direct hit and its on-hit effects | Protection |
| Paladin | Iron Resolve | +100 armor | Valor |
| Sorcerer | Arcane Acceleration | +50% cooldown recharge rate | Channeling |
| Warlock | Dark Focus | +40% cast speed | Disruption |

The AI waits until no stance is active. A manual order can replace the current stance as soon as the hero is free to activate a skill. The old cooldown continues. Stances end on expiry, replacement, death or effect cleanup. Active party stances carry across ordinary victories. Ordinary buffs coexist with them. Practice includes one copy of each stance in reserve. Expedition offers them through rewards and legacy choices. Starter bars stay unchanged.

Speed bonuses apply when an action starts. Weapon damage and armor are evaluated at impact. Arcane Acceleration advances every running cooldown, including its own, by 1.5 ticks per simulation tick. Divine Protection rolls independently for each direct weapon or spell hit, including area hits. A successful block prevents damage and on-hit effects, preserves Guard and Mark, and grants no damage-based healing or adrenaline. Separate interrupts still resolve. Periodic damage bypasses block.

## Attribute coverage

| Attribute | Parameters improved |
| --- | --- |
| Strength | Execute base, Lacerate direct hit, Sweep, Heavy Blow, Lion's Fortitude, half-weight Quick Strike, Berserker's Fury duration |
| Tactics | Execute Mark bonus, Keen Strike Mark bonus, Brace reduction, Lacerate Bleed |
| Marksmanship | Keen Strike base, Venom Dart and Blinding Shot direct hits, Mark cast time, half-weight Quick Strike, Hunter's Fury duration |
| Wilderness Survival | Venom Dart Poison, Disrupting Shot cooldown, Life Flask total healing |
| Devotion | Heal amount only |
| Protection | Aegis reduction, Purify stack count, Divine Protection duration |
| Valor | Hammerfall damage, Rally healing, Sacred Ward reduction, Replenishing Strike healing, Iron Resolve duration |
| Inspiration | Hammerfall/Sacred Ward cooldowns, Rally cast time |
| Fire Mastery | Fireball and Flame Lance damage, Ignite direct hit and Burn |
| Channeling | Frostbolt damage, Fireball/Flame Lance cast times, Arcane Barrier reduction, Arcane Renewal healing percentage, Arcane Acceleration duration |
| Hexes | Silence/Life Drain damage, Withering Hex periodic damage |
| Disruption | Silence, Withering Hex, Life Drain cooldowns, Dark Focus duration |

Attributes do not directly raise health, energy, regeneration, raw attack, attack speed, or cast speed. Shared skills can reference attributes the user's professions do not provide: those contributions simply remain rank zero. For example, a Ranger can use Keen Strike without Tactics, but a Warrior secondary permits investing in that bonus.

## Default bars and automatic behavior

| Profession | Unit template priority, highest first | Extra Expedition starting-hero behavior |
| --- | --- | --- |
| Warrior | Execute | Lion's Fortitude inserted first |
| Ranger | Mark → Disrupting Shot | Disrupting Shot moved first, then Life Flask, then Mark |
| Cleric | Heal → Purify → Aegis | No extra skill |
| Paladin | Hammerfall → Rally → Sacred Ward | Replenishing Strike appended |
| Sorcerer | Arcane Barrier → Fireball → Flame Lance | Arcane Renewal inserted second |
| Warlock | Silence → Withering Hex → Life Drain | No extra skill |

The four new heals are automatically granted only to the chosen Expedition starting hero. Recruits and Practice use template bars. Acquired copies can subsequently be equipped by eligible units. Practice primary changes only fill free slots from available copies and preserve eligible existing skills, so a changed hero's actual bar can differ from the template.

Automation evaluates equipped skills in priority order, skips manual-only copies, then falls back to basic attack. Conditions apply to AI, not manual activation:

- Heal: target at or below 90% HP, lowest HP ratio first.
- Rally: a candidate ally at or below 85% HP, then heals all living allies.
- Arcane Barrier: a candidate ally at or below 80% HP, then protects all living allies.
- Aegis/Sacred Ward: first living ally in formation and missing that status.
- Brace: missing Guard. Mark: target missing Mark. Withering Hex: target missing that curse.
- Disrupting Shot, Hammerfall, Silence: target is activating a CAST-timed skill. This is narrower than the interrupt effect itself, which can cancel any unfinished activation.
- Lion's Fortitude/Life Flask: caster strictly below 70% HP; Replenishing Strike below 90%; Arcane Renewal below 80%.
- Remaining skills have no extra authored AI conditions beyond legality/resources.
- Player focus wins eligible enemy-target ties; remaining ties follow roster order. Lowest-health rankings use ratios, not absolute missing HP.

Source: [AI presets](../content/ai/), [priority evaluation](../combat/ai/priority_ai.gd), [starter grants](../expedition/run.gd).

## Statuses, damage, and lifecycle

| Status | Category / stacking | Duration | Behavior |
| --- | --- | --- | --- |
| Mark | Tag / unique | Indefinite | One per target; Execute consumes it, Keen Strike preserves it |
| Guard | Buff / refresh | Indefinite until consumed | Flat reduction on next direct hit with damage remaining after earlier mitigation |
| Aegis | Buff / refresh | 6s | Flat reduction on every direct hit |
| Sacred Ward | Buff / refresh | 5s | Flat reduction on every direct hit |
| Arcane Barrier | Buff / refresh | 4s | Flat reduction on every direct hit |
| Bleed | Ailment / independent stacks | 8s | 2 damage each second before scaling |
| Burn | Ailment / independent stacks | 2s | 7 damage each second before scaling |
| Blind | Ailment / independent stacks | 5s | Multiply chance to hit by 0.75 per stack before checking block |
| Freeze | Ailment / independent stacks | 5s | Multiply attack and cast speed by 0.8 per stack at activation |
| Poison | Ailment / independent stacks | 5s by default | 10 damage per second per stack, combined into one tick per target |
| Withering Hex | Curse / refresh | 5s | One instance; repeated application replaces potency/source and refreshes remaining time |
| Life Flask | Buff / refresh | 8s | Total healing split across one-second ticks using cumulative rounding |
| Arcane Renewal | Buff / refresh | 8s | Healing hook after successful energy-cost action resolution |

- Direct hits combine base and bonus, subtract flat protection, then apply `round(remaining × 100 / (100 + armor))` before capping at remaining HP. Different protection statuses add their reductions; same-status reapplication refreshes/replaces rather than stacking. Protection priority is 0, Guard 10, Poison/Hex 20; ties use application order.
- Periodic damage bypasses the direct-hit/mitigation pipeline. It does not trigger hit hooks and does not build adrenaline.
- Healing cannot exceed max HP and cannot revive a defeated target in combat. Life Drain uses damage after mitigation and overkill capping.
- On-hit child effects require a landed hit and a target still alive. Flat protection can reduce damage to zero on a landed hit and still allow Poison. A successful chance-based block prevents the hit entirely.
- Refresh updates remaining duration, potency, and source but does not reset elapsed tick phase. For example, refreshed damage-over-time continues on its existing one-second cadence.
- Equipment and status modifiers support attack, attack and cast speed, weapon damage multiplier, armor, hit chance, block chance, cooldown recharge rate, energy regeneration and maximum health, energy and adrenaline. See [content authoring](CONTENT_AUTHORING.md) for stacking rules.
- Simulation runs at 60 ticks/second and rounds durations up to ticks. Due actions resolve in roster order before new actions are chosen; an interrupt at a tie cannot cancel an already-due activation.
- Costs are committed at activation start. Interrupts retain costs, start the slot cooldown, and grant neither effects nor aftercast. Successful resolution starts cooldown and authored aftercast; different skill slots have independent cooldowns.
- A completed WEAPON action dealing positive actual HP damage grants one adrenaline, capped at 3, regardless of number of targets. Cast damage and damage-free Disrupting Shot grant none. An adrenaline spender can earn one back if its damaging weapon action completes.
- Only one activation can be running per unit. Instant skills can execute during aftercast, but do not run concurrently with another active wind-up. Independent aftercast delays all block new timed activations until finished.
- Targets are collected at activation start. Dead recipients are skipped at resolution; skills do not automatically retarget. If every recipient is dead, the action cancels but its cooldown still starts.
- Target patterns are single, all rear slots, all of a side, or self. Formation's first slot is front and later slots are rear; slots stay fixed when a unit dies. Standard attack preferences effectively select the first living foe unless focus overrides them.
- Manual orders keep one pending command per hero, recheck legality when free, and bypass AI conditions. Queuing spends nothing. Invalid pending commands drop and return control to AI.
- Up to five equipped active skills plus the automatic basic attack are implemented. Copies have separate slot timers and can move between eligible heroes; simultaneous use by two heroes needs two copies.

Sources: [statuses](../content/statuses/), [combatant state](../combat/simulation/combatant_state.gd), [effect context](../combat/simulation/effect_context.gd), [battle simulation](../combat/simulation/battle_simulation.gd), [targeting](../combat/definitions/target_selector.gd), [action rules](../combat/simulation/action_rules.gd).

## Other units and enemy scaling

All five enemy templates inherit 50 max energy, 2 energy/s, 3 max adrenaline, and 1.0 attack/cast speed. These are source values before mode-specific scaling.

| Template | HP | Raw attack | Weapon time | Basic skill | Extra priority |
| --- | ---: | ---: | ---: | --- | --- |
| Guard | 36 | 3 | 1.8s | Strike | None |
| Escort | 115 | 9 | 1.8s | Strike | None |
| Burrower | 105 | 9 | 1.3s | Toxic Bite | None |
| Bombardier | 245 | 19 | 2.1s | Strike | Barrage |
| Hollow Warden | 460 | 16 | 1.85s | Venom Strike (100% weapon damage) | Nightfall |

Adventure enemy HP multiplier is `1 + 0.05 × (level − 1)`. Damage multiplier is `lerp(0.48, 0.65, clamp((level − 3)/4, 0, 1)) × (1 + 0.1 × (level − 1))`. It scales raw attack, fixed direct-damage amounts, Poison stack count, and curse damage per second. This does not increase enemy energy, speed, healing, protection, conditional damage bonuses, or skill timings. Practice routes can keep unscaled enemy templates.

Expedition uses a separate generator. Let `scale = (1 + 0.14 × threat_tier + 0.09 × difficulty)`, multiplied by 1.25 for local corruption, and by 1.3 for a regional guardian under Ancient Power. HP is `round(base_HP × scale × (1 + 0.09 × tier))`, with base HP 50 for opening guards, 105 ordinary, 135 elite, 310 guardian, or 440 final leader. It doubles generated HP while party level is at most 3. Weapon damage scales by `scale` with minimum 1 and a 0.65 multiplier for leaders; fixed damage/periodic effects scale by `scale × 0.65` on leaders or `scale × 0.75` otherwise. Local corruption multiplies attack speed by 1.15. Enemy level is metadata here; generation uses tier/difficulty and does not apply the Adventure level formula. Region/role add collectible skills to enemy bars, including support spells; units without a primary bypass profession requirements in action validation.

Sources: [Adventure enemy scaling](../party/progression.gd), [Expedition generation](../expedition/encounters.gd).

## Implemented versus design-only / review notes

1. **No profession-specific growth curves:** initial HP, energy, armor, regeneration, weapon damage and timing differ. Every level adds 40 HP.
2. Weapon hits use effective attack, including ATTACK modifiers. Attribute ranks multiply each weapon percentage before damage rounds to whole HP. Spells retain their authored amounts.
3. **No implemented resistance, critical chance/multiplier, accuracy, evasion stat, HP regeneration stat, or damage-type calculation.** Flat per-hit protection is implemented. Hit reactions are an extension point, but production dodge mechanics are absent.
4. **Future skill examples.** Fire Sword, Burning and Cinder Strike remain design proposals.
5. **Eight active slots are a design target; five are configured.** Current loadout resources do not expand with level.
6. **Attribute coverage is uneven:** Devotion currently improves just Heal; other attributes affect several skills or timings. This is inventory coverage, not a recommendation to rebalance it.
7. **Names can imply more than their effects:** Silence interrupts without applying an ongoing silence; Disrupting Shot interrupts without dealing damage. Mark is shared, despite appearing on the Ranger's default bar. Heavy Blow is also shared despite Strength scaling.
8. **Expedition and Adventure recovery rules intentionally differ:** avoid interpreting Adventure's fallen-until-camp rule as the Expedition implementation.

### Migration verification

Godot 4.8 headless runs reproduced all 324 rows from the pre-migration `tools/early_battles.gd` sample. The fixture compares hero, seed, mode, level, node, ticks, outcome, HP and healing. The Adventure runs starting at levels 1, 10 and 20 each finished with 80 wins and retained their baseline duration, damage and healing.

The reference battle ended on tick 952 at both 24 and 144 FPS. The Sandbox suite compares the two demonstrations at both rates, including event history, HP, resources, cooldown work, random generator state and active effects. The mode checkpoint tests temporarily register example status definitions to exercise the real loaders without adding any skills to the player catalog.
