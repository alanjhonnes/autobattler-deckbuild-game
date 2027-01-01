# Content authoring

The game composes typed Godot Resources. Add content to [the catalog](../content/catalog.tres), then run validation and the relevant tests. Existing visual phases, effects, AI conditions, and status behaviors can be reused without adding skill/enemy ID cases.

When adding or changing a mechanic, check what authors see in the Skill and VFX editors. Update [field and dropdown hints](SKILL_WORKBENCH.md#maintaining-editor-hints) alongside the behavior, including changes to units, limits and when an option applies. For example, if a duration changes from seconds to ticks, update the field label, tooltip and any option examples that use that duration.

Treat [workbench support](SKILL_WORKBENCH.md#keeping-the-workbenches-in-sync) as part of implementing a mechanic. Verify the complete authoring workflow in each affected editor. For example, a new battle event may need both a skill reaction option and a VFX cue with matching sample data and playback.

## Authoring skill types

1. Duplicate an example from [app/dev/examples](../app/dev/examples) and give the skill and its embedded status unique IDs. The templates stay outside the playable catalog.
2. In the SkillDefinition Inspector, select **Type Flags**. **Inherited Types** shows additional matches. An empty selection is valid. Set timing, targets, energy and effects separately. A cast time alone never makes a skill a Spell.
3. Set the reaction, empowerment or equipped-skill condition. Use lowercase IDs such as `flash_enchantment`. Every `required_tags` entry must match. At least one `any_tags` entry must match if present. Any `excluded_tags` match vetoes the rule. A hybrid triggers one rule once. Add `basic` to exclusions for equipped attacks only.
4. For each ApplyStatusEffect, leave **Override Types** off for the defaults in [Active skill types](GAME_DESIGN.md#active-skill-types). Turn it on to choose the exact status types, including none. The status category still controls stacking and ordinary cleansing.
5. Run `godot --headless --path . --script tests/run_tests.gd -- --suite=skill_types` to check the catalog and examples. The validator checks authored values before discounts. A Spell needs energy even if a Sigil later makes it free.

| Starting resource | What to change |
|---|---|
| [Focused Casting](../app/dev/examples/focused_casting.tres) | A Sigil for the next damaging Spell. Change the grant's required tags and modifiers. Exclude `instant` when improving cast speed. |
| [Honed Edge](../app/dev/examples/honed_edge.tres) | Physical Enhancement with an AFTER_HIT reaction requiring `attack`. The extra damage is indirect to avoid another hit. Set `once_per_action` to limit the payout across hits and targets. |
| [Last Light](../app/dev/examples/last_light.tres) | Flash Enchantment with a self-only end heal. Change the payload or duration. The heal also fires on dispel. |

For a dispel, use CleanseEffect with category BUFF and `required_types` containing `enchantment`. For reactions, choose ACTION to inspect the current action, STATUS for the affected effect, or SOURCE_SKILL for the original skill. On expiry there may be no current action. The original types remain on each saved stack. Refresh replaces that stack's source and extension preserves it. Every saved stack includes both type lists, even when empty.

### Reusable combat rules

- Set `exclusive_group` to share one slot across statuses. A different member replaces the occupant. Refresh preserves the slot. Stances use the reserved group `stance`. Weapon effects infer groups from carried types unless explicitly configured.
- Combine `attack_condition` with a fractional `attack_bonus` on a status. Aim for the Eyes! checks the target for Blind. The status index tracks conditional bonuses, exclusive groups and empowerments separately.
- Use `healing` for direct healing and `delayed_healing` for HealEffect reactions. On flat heals, use `bonus_condition` and `bonus_multiplier` for conditional healing and wrap the heal in `TargetedEffect` for redirection. For the most injured ally, use `LOWEST_ALLY` with `MISSING_HP ≥ 1` and `prefer_caster_on_tie` to give the caster priority on equal HP ratios. See [Last Prayer](../content/statuses/last_prayer.tres).
- Party effects count living allies or enemies for damage or adrenaline. Choose a base, amount per unit and optional injured-only filter. Indirect damage with `life_steal` heals for HP actually removed. RestoreEnergyEffect can send energy to the caster.
- EquippedSkillCondition with `require_usable` checks automatic follow-ups against current readiness, target conditions and the combined cost after discounts. CastingCondition uses the adjusted activation time. A tie is too late.

## Arenas

The default 1920 × 1080 window gives the battlefield 1920 × 840 pixels. Author formations and effects in the central 1280 × 560 logical field, starting at Y = 76 on the sprite canvas. The camera shows extra scenery on both sides on ultrawide displays. Check that props, light pools and particles repeat across both edges during travel.

To make another forest clearing, duplicate [forest.tscn](../content/arenas/forest.tscn) and [forest.tres](../content/arenas/forest.tres). Assign the new scene to the resource and give it a unique ID. In the 3D editor, move the markers under Grove, Canopy, Roots and Mushrooms. Adjust each marker’s radius, then set the scene’s detail seed and density. The generator builds the final geometry when the stage loads. The same seed and marker order reproduce the layout.

Duplicate an existing mushroom marker to add a cluster. Negative Z puts it on the far bank and positive Z puts it among the faster foreground roots. The radius sets the size of the main cap and its pool of light. Enable **Amber** for warm light or leave it off for cyan. The cap, spores and lights travel together. Keep the center of the path clear and check the placement in both a walking preview and the nine-enemy Shield Wall fight.

For a different location, duplicate [template.tscn](../content/arenas/template.tscn). Place prop scenes under Distance, Middle and Near. Keep the layer origins at zero. Each layer repeats its children across a 1280-unit span by default and moves by its own travel distance per fight. Set **Repeat Width** to a wider span for a lone landmark. The [Emerald Steppe](../combat/view/emerald_steppe.gd) uses 2048 for the oak and 1280 for grass rooted to the path. For custom procedural geometry, extend [arena_scenery.gd](../combat/view/arena_scenery.gd) and register generated layers in `build()`. Keep live materials on the scene.

The orthographic camera keeps the same angle across encounters. Set travel distance independently of Z. Start with 0 for the moon and stars, 6–8 for distant sky details, 16–32 for the skyline, 64–144 for nearer trees and 1664 for foreground props. Use `GROUND_TRAVEL` (1280) for the path and all props rooted along its edges, including lamps, bushes, mushrooms and pillars. Keep distant silhouettes small and soften their contrast with haze.

The ground lies at Y = 0. A point at Z = 0 projects to sprite canvas Y = 449. Increasing Z by 100 moves it 30 logical pixels down. The three depth slots use Z = −460, 5 and 470. Try Z = −740 for the distance, −560 for the far edge of the path and 650 for foreground corners. Keep the center open and check that the near props stay clear of feet, labels and targeting rings during travel.

The template’s Near layer draws in front of units. Enable **Foreground** on any other layer that should overlap them. For procedural scenery, call `mark_foreground(span)` after building its geometry. The two cameras share lights and the same lens shader. Preserve the input texture’s alpha in the lens so fighters show through gaps in the foreground.

The arena resource selects the scene, sky, ground, lens, reflections, fireflies, pollen and ember sources. Sky shaders receive `drift`. The ground receives path movement as `travel` and the far bank’s movement as `bank_offset`. Assign the scenery’s `bank` to the layer carrying the lanterns or mushrooms. The lens receives that layer’s movement as `travel` and the first layer’s offset as `shore`. With no bank assigned, the lens follows the path. Drive motion with the supplied `clock` so it pauses with battle. Use a spatial light function on surfaces that respond to spells.

Preview any arena and existing encounter by file name, with no save changes. Use `still` to pause at setup, `walk` for the approach or omit the last argument for immediate combat.

~~~powershell
& $godot --path . --script tools/preview_arena.gd -- emerald_steppe shield_wall
& $godot --path . --script tools/preview_arena.gd -- forest bombardier walk
& $godot --path . --script tools/preview_arena.gd -- waystation mark_and_execute still
~~~

To schedule a location, duplicate [opening.tres](../content/arenas/opening.tres), set its inclusive fight range and level, and add it to Arena Ranges on [Battle](../app/battle.tscn). The first matching entry wins. Adventure opens in the forest for fights 1–10, then visits the [Waystation for fights 11–20](../content/arenas/second_leg.tres). Unassigned fights and standalone practice use the [Emerald Steppe](../content/arenas/emerald_steppe.tres). Leave Preview Arena empty for normal progression. Run the arena and battle effects tests with graphics enabled to compare spell lighting across surfaces.

## Definition identity and ownership

Give every unit, profession, weapon, skill, status, and encounter a unique, stable ID within its category. Display titles can change. Resource references connect authored content; IDs connect saves and historical events.

PartySetup creates a persistent hero identity for each roster entry and an acquired-copy identity for each skill copy. Copies of the same definition can be assigned separately. Definitions and AI presets are read-only. Preparation tunes private copies, and each runtime skill slot owns its timer. Do not store HP, cooldowns, manual orders, or source attribution on a shared Resource.

The practice pool still starts with one copy per available skill, and its skill limit remains five. Larger-capacity and repeated-copy cases are test fixtures, not a new acquisition or run-editor flow.

## Complete example: Frostfang sentry

The complete example lives in [tests/fixtures](../tests/fixtures/). It runs through the shipping simulator and view.

| Resource | Configuration |
| --- | --- |
| [frostbite.tres](../tests/fixtures/frostbite.tres) | Ailment category, independent stacks, two-second duration, periodic damage behavior, owned attack-speed modifier |
| [frostfang.tres](../tests/fixtures/frostfang.tres) | A hit followed by Frostbite only when that hit lands; damage scales with Strength |
| [training_spear.tres](../tests/fixtures/training_spear.tres) | Independent weapon identity, 1.1-second attack time, existing sword rendering shape and thrust visual |
| [sentry.tres](../tests/fixtures/sentry.tres) | Unit stats, that weapon, an existing actor profile, and Frostfang |
| [extension_encounter.tres](../tests/fixtures/extension_encounter.tres) | The existing Warrior against the new sentry |

To make this content available in a game catalog:

1. Add its status, weapon, skill, unit, and encounter to the corresponding catalog arrays. For external statuses, use [Register statuses…](SKILL_WORKBENCH.md#registering-statuses) in the Skills workbench to review and append definitions with their linked edits. Other catalog arrays remain separate.
2. Add a SkillRule preset to the reserve array if the skill should be offered in preparation.
3. Add the weapon to a profession's permitted weapons if that profession should equip it. Keep the default weapon in the permitted list.
4. Run the extensibility checks. The catalog does not discover folders or infer availability from a filename.

The extensibility suite builds that catalog without changing the default practice offerings.

## Skills and hit-dependent effects

### Skill Codex

Register one canonical AI rule per collectible skill in the catalog’s `collectibles` array. Use the skill definition ID, independent of the number of party copies. Keep basic attacks and enemy-only skills out of this list. Register the skill and its playable source separately as usual. The Codex reads profession, weapon, targeting, scaling, effects and status relationships from those definitions. A missing profession places the skill in Shared.

Put starting skill IDs in `starting_knowledge`. A skill outside that list is discovered the first time a player successfully resolves it. Set `discovery_hints` by skill ID to override a hint. A hint is display text only. A future trainer or reward should call `SkillKnowledge.discover(id)` to grant permanent discovery alongside the run copy.

### Authoring effects

Create a SkillDefinition with a stable ID, timing, costs, optional profession/weapon requirements, a TargetSelector, and a SkillVisual. Effects execute in authored order while the recipient lives.

Use HitEffect for linked consequences. Set hit to a damage producer. Put ailments in on_hit, which requires a landed hit and a surviving recipient. Put caster recovery in on_damage_self, which requires HP loss and works on a killing blow. Use HealEffect's hit percentage for Life Drain or a scaled flat amount for Replenishing Strike. InterruptActivationEffect accepts optional on_interrupt payloads. Independent effects belong in the main list.

DamageEffect supports base attack damage or an authored amount, optional bonus status, and consume/exploit behavior. ApplyStatusEffect applies a tag or buff. The Guard, protection, and periodic-status application modules configure potency/duration through the same underlying status lifecycle. CleanseEffect selects a status category and removes the newest eligible instances.

Each effect provides its own description, glossary, validation, scalable parameters, and status relationships. The tooltip renderer does not enumerate effect classes.

## Attribute and level scaling

Each scalable field holds a [ScalableParameter](../combat/definitions/scalable_parameter.gd). Edit its `base`, optional `scaling` and optional `formula` in the Inspector. The owner supplies the unit and decides when the value is read. For example, edit `amount_parameter` on DamageEffect or `stack_count_parameter` on DamageOverTimeEffect. Ailments scale their stack count. Set damage per second and duration on the status. Leave the skill duration at -1 to inherit it or supply a positive override.

Weights use the stable attribute keys declared by professions. The default multiplier is 1 + 0.1 × weighted rank, rounded to an integer. Timing resources explicitly configure the existing reduction curve and floor. Catalog validation rejects unknown attribute keys and nonfinite weights.

For fixed gains, set `add_per_step` on the parameter's AttributeScaling. A nonzero value replaces the multiplier with `base + add_per_step * floor(weighted_rank / step_ranks)`, bounded by `minimum`. Keep `step_ranks` at 1 for a gain every rank. Signet of the Hunt uses 5 to award whole stacks. Turn off `integer` for seconds and percentage points.

Use `value_parameter` on flat stat modifiers, `attack_bonus_parameter` on conditional Attack bonuses and `percent_parameter` on Sigil modifiers. Enter 50 for a 50% bonus. For ranked text, use `description_template` and point `description_values` at the same parameter resources in placeholder order. For example, `Gain {0} armor.` references the armor modifier's parameter. Nested reactions can share these references. The build preview links them to their scaling curves.

Run `godot --headless --path . --script tests/run_tests.gd -- --suite=skill_scaling` to verify rank values, breakpoints, previews, saves and combat effects.

There are no effect-index property paths. Reordering a skill's effects does not change their scaling targets. Tuning walks each distinct nested effect once, even when several groups reference it. A new effect declares its fields once in `scalable_values()`. The shared implementation tunes the private copy, lists its attribute rules, validates them and generates scaling text. Call `super.validate()` when adding effect-specific checks.

```gdscript
func scalable_values() -> Array[Value]:
    return [Value.new(amount_parameter, Value.Unit.COUNT, Value.Role.DAMAGE)]
```

Use `Value.Unit.WEAPON_PERCENT` for coefficients that keep their fractional precision until the hit. Use `Value.Unit.SECONDS` for timing and disable integer rounding on the AttributeScaling resource for fractional durations. The short-lived bindings are created during preparation and inspection. Combat reads the prepared values.

Set `attack_damage` on each weapon. Enable `weapon_mode` on DamageEffect and set `amount_parameter.base` to 100 for a basic hit. The conditional `bonus_parameter` uses the same unit. With weapon mode off, both values are flat damage. Enemy scaling calls each distinct effect’s `scale_enemy` hook.

ScoutingParameter references a skill, a stable effect key, and a typed parameter enum. It evaluates a private scaled copy. Set a key on the intended effect and bind its token in the encounter's scouting text; do not rely on the first damage effect in the encounter.

## Statuses and modifiers

StatusDefinition owns identity, category, stacking policy, default duration, behavior modules, presentation flags, and typed stat modifiers. StatusInstance owns source, potency, remaining ticks, and application order.

Unique tags stay singular. Refresh policies update the existing instance. Independent stacks retain separate timers and ordering. Cleanse removes eligible instances newest first. Mitigation behaviors sort by declared priority and application order; Aegis resolves before Guard. Periodic damage retains its existing bypass behavior.

Weapons and statuses accept `stat_modifiers` entries from `combat/definitions/stat_modifier.gd`. Choose a `CombatStat.Type` and an operation. The original status `modifiers` dictionary still supplies flat values.

- `FLAT` adds units to the base. For block chance, 0.10 adds ten percentage points.
- `INCREASED` adds fractions together before scaling the flat total. The combined factor cannot fall below zero.
- `MULTIPLY` applies each factor independently. An attack of 20 with +5 flat, two increases of 0.30 and 0.20, and a 1.5 multiplier yields 56.25 before skill scaling and rounding.
- `OVERRIDE` replaces the result. Highest priority wins. Ties use the last entry in source order, with equipment first and active statuses in insertion order.

The resolver clamps block chance to 0–1 and rounds capacity to whole units with a minimum of one health and zero for other pools. In combat, increasing capacity leaves current resources unchanged and reducing it discards excess. Treat authored resources as immutable during battle. Applying or removing a status invalidates cached stats. Current actions capture speed at activation. Live previews use current stats and cooldown estimates account for known expirations, assuming no new effects.

DamageOverTimeEffect takes a periodic StatusDefinition. Independent stacks of one ailment on a target share a tick schedule across casters. Their combined damage triggers one AILMENT_TICK and one damage event. Natural expiration pays the unpaid fraction of the last interval. For example, 8 damage/s over 1.5 seconds deals 8 damage at one second and 4 at expiry. Cleansing, replacing or spending a stack grants no extra tick. New ticking behavior can extend StatusBehavior. It must expose validation and use EffectContext operations rather than scene nodes.

## AI and targeting

SkillRule combines a skill, manual-only setting, conditions, and ordered rankings. The inspector and automatic selection call `SkillRule.unmet_condition` with the actual slot. Use `CombatConditionAdapter` for HP ratio thresholds or a zero-count status query. The [shared stance check](../content/ai/conditions/no_stance.tres) counts Stances on the caster. Use [status windows](../combat/ai/status_window.gd) for effects that must last through the wind-up.

[Party conditions](../combat/ai/party_condition.gd) count living allies or enemies matching a condition. A single match for the optional `any_match` condition also qualifies. For example, [Fear No Evil!](../content/ai/fear_no_evil.tres) accepts either two allies at or below 60% HP or one cursed ally. Required secondary recipients already gate manual and automatic activation, so avoid repeating the same check in an AI rule.

Use the TargetSelector for anchor validation, automatic/manual anchor selection, recipient collection, and preview labels. Existing selectors implement single, self, rear, and all. Rear membership uses original formation slots. Group recipients lock at activation, and dead recipients are skipped at resolution.

For a new condition, extend AICondition and implement matches, describe, validation, and any referenced status declarations. For a new selection shape, extend TargetSelector. Do not patch the party editor or simulator for an individual skill.

## Visuals and formation

ActorProfile chooses a finite silhouette renderer and supplies pixel scale, chest position, weapon anchor override, rank, and tint. WeaponDefinition supplies a drawing shape, ranged animation flag, tip, attack time, and attack visual.

[SkillVisual](../combat/view/skill_visual.gd) holds a tint, power, icon and optional references to reusable [phases](../content/vfx/). Choose an audio family explicitly. Enable `cast_audio` for the casting hum and spell release. The motif is a search label. A basic attack may follow equipment or use a unit override.

To make a new projectile skill, create a SkillVisual and assign the [fire circle](../content/vfx/cast/fire_circle.tres), [Fireball flight](../content/vfx/flight/flame_22.tres) and [explosion](../content/vfx/impact/flame.tres) to casting, projectile and impact. Reuse those Resources unchanged or save a unique copy of just the phase you want to edit.

- A VisualPhase owns an ordered list of VisualComponents. Use a unique key per component. Set its layer, anchor, offset, scale, rotation, tint, opacity, timing, optional progress curve and gradient. Delays and durations are in simulation seconds. A zero component duration uses the parent duration. Wind-ups and flights end with their action. Delays can extend a resolved contact. Persistent phases loop on the status clock.
- ProjectileProfile samples a straight, parabolic, height-adjusted, curve or beam path. Set seconds and flight fraction to cap travel within the existing activation. The sampler uses the live weapon tip and the locked recipient. Trail and projectile-body components require a projectile profile.
- Event cues may select a caster, target, original target, granter or reaction owner. All matching cues run in order. Choose event, activation, recipient per activation, status application or recipient per tick for repetition. Conditions are combined with AND. Disable `replace_default` to layer a visual over the usual effect. [Replenishing Strike](../content/visuals/replenishing_strike.tres) uses a separate caster heal while retaining weapon contact. [Focused Casting](../app/dev/examples/focused_casting.tres) gives its grant a persistent visual, consumption and expiry cues, and a separate [overlay](../content/vfx/empowered.tres) for the action that spends it.
- Test a phase in **Tools → VFX & Game Feel**. Select a skill or preset near the bottom, open **Diagnostics** to isolate a component or switch layers, then pause, step or jump to contact. Simulation mode supplies real prerequisites. Single and triple modes permit unrestricted art checks.

### Skill emblems and persistent effects

Use the same symbol from [Insignia](../combat/view/vfx/insignia.gd) for the skill icon, status badge and effect component. Keep each primary impact under `content/vfx/impact/<skill_id>.tres`. Assign the visual to the skill and its lasting status so loading an active effect restores its appearance even when the original caster is absent.

- Shouts draw one wave at the speaker and a crest per recipient. Attach a separate cleanse cue for chains, as in [Fear No Evil!](../content/visuals/fear_no_evil.tres).
- Signets draw an engraved medallion during activation. The resolution event records contributor IDs, actual new stacks or the healing condition so later animation frames use the original outcome.
- Weapon effects use the current grip and tip. Physical coatings sit inside the magical outlines. Enable `on_hit_feedback` on the status visual to show indirect damage and non-prominent ailment applications. Budget decorative particles with `canvas.reserve()`.
- Sigils use separate orbit lanes on a shared clock. Set the same lane on the persistent glyph and its [empowered overlay](../content/vfx/sigil_of_celerity_overlay.tres). The number of dots follows the live use count. Consumed overlays travel with the matching activation through casting, flight and impact.

Run the `skill_visuals` simulation suite for event snapshots and overlay routing. Run `tests/visual_runtime_test.gd` with rendering enabled to exercise active layers, charge consumption and projectile overlays.

FormationProfile stores party ranks and the currently supported spacing/depth presets. Combat targeting ranks are independent of scenery placement. The game still supports its existing party and encounter sizes.

To add a drawing primitive, subclass [VisualComponent](../combat/view/vfx/visual_component.gd), implement `paint` and validate its exported fields. Keep playback data in VisualEffectContext. Use the canvas particle allowance for decorative loops. See [SparkEffect](../combat/view/vfx/spark_effect.gd).

## New mechanics and reaction hooks

For an example of a new effect module, see [recover_on_hit.gd](../tests/fixtures/recover_on_hit.gd). It implements a caster heal using EffectContext, describes itself, and validates its amount. No simulator or tooltip dispatcher change is required.

CombatReaction is a synchronous extension point on CombatantState. Active status behaviors can implement `react(hook, context, status, owner_id, result)`. Use `context.actor_id()` and `context.target_id()` to distinguish the attacker from the defender. Hit attempts can adjust `HitResult.base` or `bonus` or prevent the hit by clearing `landed`. Treat resolved results as read-only. See [the one-use evasion test](../tests/effect_resolution_test.gd). Hooks distinguish hit attempt, resolved hit, successful buff application, and completed action. Hit hooks are per hit/recipient; action completion runs once after all effects and before cooldown/aftercast completion. An interrupted/cancelled action does not emit action completion.

Reactions use the originating EffectContext for controlled operations and retain source attribution. Active statuses run first in ascending priority and application order. Removed statuses skip pending callbacks, and new statuses participate starting with the next notification. Registered reactions follow in registration order. Nested notifications are bounded. They must never subscribe to the view's presentation-event cursor.

Only one stance can be active at once. A successful entry and a natural expiry are distinct hooks. Refreshing a stance does not count as entering it again.

### Dynamic skills

See the [dynamic skill fixtures and regression tests](../tests/dynamic_skills_test.gd). These build Resources in memory and leave the playable catalog unchanged.

#### Shared values, formulas and conditions

Create a [CombatValue](../combat/definitions/combat_value.gd) for each input. Choose the target by default or enable `caster`. Read HP, maximum or missing HP, health fraction (0–1), energy, adrenaline, armor, stacks of one status, distinct ailment types, or the shortest or longest remaining time in seconds for a named status. Missing stacks give zero. Paid resources require an action. Event amounts require a compatible reaction.

Attach an [EffectFormula](../combat/definitions/effect_formula.gd) to a supported parameter. Each [FormulaTerm](../combat/definitions/formula_term.gd) references a CombatValue and has a coefficient, operation and optional attribute rule. Relative scaling multiplies the coefficient by the attribute multiplier. Fixed scaling adds gain × weighted rank, even when the coefficient starts at zero. A nonzero add_per_step overrides either mode and adds that amount per completed step_ranks interval of weighted rank. Coefficients keep fractional precision.

1. Add all **Add** contributions to the prepared base. For a weapon hit, use the damage derived from the weapon percentage.
2. Multiply by one plus the sum of **Increase** contributions. Clamp that factor to zero or higher.
3. Multiply separately by one plus each **More** contribution. Clamp each factor to zero or higher before multiplying.
4. Apply the formula minimum and maximum. A maximum of −1 means no cap. Apply any output modifiers before flooring formula-driven integer results. Preserve seconds until tick conversion.

For 10% more damage per Poison stack, set operation to More, coefficient to 0.10 and value to target Poison stacks. Three stacks give one factor of 1.30. Conditions sharing that input still see 3. Skill descriptions show rules without live estimates.

| Parameter | When the game reads it |
| --- | --- |
| Party effect base_parameter and per_unit_parameter | Evaluate each formula once against the original target. Add the per-unit result for every eligible member. |
| RestoreEnergyEffect flat_parameter | Evaluate against the original target before routing energy to the recipient. A formula takes precedence over the adrenaline fallback even when the base is zero. |
| SkillDefinition energy_cost_parameter, adrenaline_cost_parameter and cast_time_parameter | Use caster values before payment at actual start. A timed cast takes at least one tick. |
| SkillDefinition cooldown_parameter | Use caster values at completion, cancellation or interruption. Completed actions include refunds and resolution reactions. |
| MultiHitEffect hit_count_parameter | Once per recipient when the effect starts. Zero skips the strikes. The maximum is 64. |
| ApplyStatusEffect stack_count_parameter, duration_parameter and potency_parameter | Use the strike snapshot for on-hit effects. Resolve the group once before applying stacks. Zero calculated count or duration skips application. A duration base of −1 inherits the status duration. |
| DamageEffect, IndirectDamageEffect and flat HealEffect amount_parameter | Recalculate for each effect resolution. The conditional damage bonus stays separate. |

Action costs and timing reject target, paid-resource and event inputs. Other fields such as cleanse limits and conditional bonuses support attribute scaling only. A parameter without a formula keeps its existing rounding rules.

Use [CombatCondition](../combat/definitions/combat_condition.gd) to compare the raw input to a threshold. Combine checks with ALL, ANY or a single-child NOT. The same condition can serve three purposes.

| Placement | Result when false |
| --- | --- |
| SkillDefinition.activation_requirement | Reject the start before payment. A queued action must qualify when it starts. |
| CombatConditionAdapter in SkillRule.conditions | Skip the candidate during auto play. Manual use remains available. |
| ConditionalEffect with check CONDITION | Skip just the child effects for that recipient. |

For Rupture, compare the target's Bleed count with 3 using AT_LEAST. Give DamageEffect a zero base and a STACKS term with coefficient 8. If four stacks fall to two during the wind-up, the skill resolves for 16 before mitigation. The original requirement only controls activation.

#### Queries, consumption and secondary recipients

Use [StatusQuery](../combat/definitions/status_query.gd) with `CombatValue.field = QUERY`. Combine a status, category, required carried types (all must match), source and inclusive remaining-time bounds. The source is relative to the acting unit. A specific source ID is a battle unit ID. Duration filters and duration measurements ignore untimed effects. Empty results give zero.

Choose `COUNT` for matching instances, `DISTINCT_STATUSES` for unique definition IDs, `DISTINCT_TYPES` for the union of their carried types, `PRESENT` for 0 or 1, or `SHORTEST` and `LONGEST` for seconds. An Imbuement carrying Enhancement counts once as an instance and twice as distinct types.

Use the same query in a formula, activation requirement, trigger condition or AI-only `CombatConditionAdapter`. To prefer a target, set `TargetRanking.kind` to `HIGHEST_QUERY` or `LOWEST_QUERY` and pick the query and measure. Later rankings break ties.

[ConsumeStatusEffect](../combat/effects/consume_status_effect.gd) spends matches on the target or caster. Choose newest, oldest or shortest remaining first. Set `distinct` for one instance per definition, `count = 0` for all, or `minimum = 0` for an optional cost. A required top-level cost gates automatic and manual activation. It checks again at resolution. If the minimum is unavailable, nothing is removed and the result is zero. All selected instances leave before their end triggers run, with reason `CONSUMED`. Use `CombatValue.CONSUMED_COUNT` in subsequent effects in the same branch. A child inherits the count and keeps its own changes local.

[TargetedEffect](../combat/effects/targeted_effect.gd) runs its children on the caster, original recipient, current enemy, all allies, all enemies, lowest-health ally by percentage, or first other eligible enemy. Current enemy uses a living enemy targeted by the caster's active action, then party focus for friendly actors, then roster order. Use `exclude_original` and a recipient condition to narrow candidates. Ties follow roster order unless `prefer_caster_on_tie` is enabled for `LOWEST_ALLY`. Set `snapshot_original` to read formula inputs from the original recipient before applying a payload to another unit, as in [Signet of Disruption](../content/skills/signet_of_disruption.tres). A required top-level branch needs an eligible recipient for automatic or manual activation. Set `optional` for a bonus. Recipients are selected again when the branch resolves. Nested branches can return to the original recipient.

Use a single primary target for a party-wide follow-up. The branch runs once **per parent recipient**. A top-level branch targeting surviving allies can still resolve after its preceding hit kills the primary enemy.

For example, to drain up to three distinct Curses, set the query category to Curse, enable distinct consumption and set the count to 3. Follow it with damage using the consumed count, then a caster branch with a heal using the same count. Give the AI a distinct-status threshold of 2 and rank by highest distinct count. Manual commands can still spend one. See [the combat tests](../tests/dynamic_skills_test.gd) for working examples.

#### Same-tick strikes

Give [MultiHitEffect](../combat/effects/multi_hit_effect.gd) a count from 1 through 64 and one DamageEffect or HitEffect. Each target receives the whole sequence before the next target. Each strike reads fresh values before damage and on-hit effects. The opening hit cannot satisfy its own prior-state condition by adding a stack. A later strike can use it. Resolve reactions immediately, including Guard granted between strikes. Roll accuracy and block separately. Stop against a dead target or when the attacker dies.

Payment and empowerment use occur once at start. One action owns all hit results and earns at most one normal completion, cooldown, refund and adrenaline award. Repeated strikes share an activation ID. Nesting repeat wrappers is invalid.

#### Choosing a stacking policy

Set `StatusDefinition.stacking`. The default settings preserve existing skills. Use ordinary `REFRESH` for stances and empowerments. Use independent timed stacks for ailment operations such as duplication and conversion.

| Setting | When the same status is present |
| --- | --- |
| `UNIQUE` | Ignore the duplicate. |
| `REFRESH` | Use the incoming potency, source and duration. |
| `REPLACE_WEAKER` | Refresh only for higher potency or equal potency with a longer duration than the remaining timer. An untimed status wins a duration tie against any finite timer. |
| `EXTEND_DURATION` | Add time to the remaining duration. Keep the original potency, source and next scheduled tick. Requires a timed status. |
| `ADD_POTENCY` | Sum the potency, keep the longer of the remaining and incoming durations, and preserve the original source and tick schedule. |
| `INDEPENDENT` | Create a stack with its own timer. Set `max_stacks` and `at_limit` to control what happens at the limit. |

For either merge policy, set `max_potency` and `max_duration` (seconds) independently. Zero means no authored limit. Both caps apply from the first application. A positive duration cap bounds an otherwise untimed Add Potency effect. Use a behavior that reads potency, such as absorption or periodic damage. A flat stat modifier contributes once per instance regardless of potency.

If Hero A’s Burn deals 10 damage per second with 3 seconds left and Hero B applies 6 damage per second for 4 seconds, Extend Duration yields 10 per second for 7 seconds. Add Potency yields 16 per second for 4 seconds before caps. Hero B receives application credit. Hero A keeps periodic damage, kill credit and the original skill and rank snapshot.

Accepted repeat applications on a single instance and oldest-stack refreshes emit one `STATUS_APPLIED` with `refreshed = true`. This includes merges already at both caps. They do not end the status. Set `preserve_on_refresh` on rules whose cooldown and use count should survive. Rejected attempts grant no application rewards.

For independent stacks, `at_limit = REJECT` is the default. Set `at_limit = REFRESH_OLDEST` with a positive `max_stacks` to rotate stacks. At the authored limit, the earliest application takes the incoming potency, duration and owner, joins the remaining stacks’ periodic schedule for ailments and becomes newest. Given A, B, C in order, the first refresh yields B, C, A. The next refresh selects B, and a cleanse immediately after that removes B first. Conversion and duplication always require a free destination slot.

#### Stack limits and expiry

Set `StatusDefinition.max_stacks` on an independent status to limit how many stacks of that status a recipient can hold across all sources. Zero leaves the following simulation limits in force.

- One `ApplyStatusEffect` can apply up to 256 stacks per resolution. Larger authored bases fail validation. Larger calculated counts are capped.
- One recipient can hold 512 independent stacks across all statuses.
- All combatants share a budget of 4,096 independent applications, including oldest-stack refreshes, per simulation tick. Removing a stack frees a slot on its recipient, but does not refund that tick’s budget.

Applications beyond simulation safety limits are rejected without triggering `STATUS_APPLIED`. Conversion checks destination capacity before spending a source stack. Timed statuses last at least one tick for any positive duration. A final damage tick still fires, but duplication skips a stack with no time remaining.

#### Ailment changes

Configure [AilmentOperationEffect](../combat/effects/ailment_operation_effect.gd) with a timed independent ailment. Select newest first by default, or enable oldest first. Count zero selects all. Selection happens once before mutation.

| Operation | Behavior |
| --- | --- |
| EXTEND | Add seconds without moving the next tick. An extended stack can outlast its original duration through a save. |
| REFRESH | Restore the original applied duration while keeping the tick phase. |
| DETONATE | Spend damaging stacks and deal their remaining scheduled damage in one indirect payout per target. Skip non-damaging stacks. No extra tick events fire. |
| CONVERT | Evaluate the destination before spending each source stack. A zero count or duration skips the exchange. Any positive whole count produces exactly one fresh stack. |
| DUPLICATE | Copy potency, original duration, remaining time and tick phase. A positive stack cap limits the total on that target. |

Conversion commits both stack changes before consumption reactions run. Those reactions see the new stack and cannot take its slot. A failed exchange leaves the source intact. Detonation stops and forfeits its pending damage if a consumption reaction kills the caster.

Conversion and duplication attribute new stacks and their damage to the manipulating unit. Each new stack emits STATUS_APPLIED. Existing trigger limits still apply. Extending or refreshing a timer preserves ownership and emits no application trigger.

#### Cooldown and damage configuration

[AdvanceCooldownsEffect](../combat/effects/advance_cooldowns_effect.gd) filters the recipient's running cooldowns by required and excluded tags. Add flat seconds and a percentage of remaining work. Select all matches or only the longest. The originating binding is excluded by default. Increases stop at the original duration. Use [Cooldown Need](../combat/ai/cooldown_need.gd) on a reduction skill to require enough remaining work after cast time. Afterglow uses the same effect on Stance expiry.

Use a conditional Attack bonus parameter with an effect formula for per-target calculations. Its units are percentage points. [Predator's Focus](../content/statuses/predators_focus.tres) multiplies the target's Mark count by 15 and caps the result at 45. General stat modifiers can multiply healing dealt, healing received, direct damage dealt and periodic damage dealt. Periodic damage uses each contributing source's multiplier before the group total is rounded.

#### Reaction counters

Set `every` to N to trigger on every Nth qualifying event. Choose `GLOBAL`, `TARGET`, `SOURCE` or `SKILL` to group progress and activation limits. Each reaction instance owns its counters and shares one internal cooldown across its groups. Use `AFTER_HIT` with required tag `attack` to count landed weapon hits. Enable `once_per_action` to count only one qualifying event per activation.

Status refresh resets progress unless `preserve_on_refresh` is enabled. Party checkpoints keep progress for carried statuses and discard enemy identities between encounters. See [Hunting Instinct](../content/statuses/hunting_instinct.tres) for one activation per target and [Weapon of Justice](../content/statuses/weapon_of_justice.tres) for repeated groups of three.

#### Additional reaction hooks

Attach these hooks to TriggeredReaction. Use the TARGET side for defensive reactions and the ACTOR side for the attacker or tick source. The default payload recipient is the rule owner.

| Hook | Event |
| --- | --- |
| DAMAGE_TAKEN | Each positive HP loss after mitigation, including periodic and indirect damage. |
| BLOCK | Each actual chance block. Guard absorption, misses and armor do not count. EVENT_AMOUNT reads the blocked amount. |
| HEALTH_CROSSING | A living unit crosses below health_threshold. Set crossing_up for healing back to or above the boundary. |
| AILMENT_TICK | Each scheduled periodic damage tick of an ailment stack. |
| KILL | One fatal transition attributed to its known source. An absent previous enemy receives no credit. |

DAMAGE_TAKEN and BLOCK cannot use once_per_action. Use a cooldown or activation limit to restrict them. A crossing below 50% fires on 50 → 49 HP out of 100, stays quiet at 49 → 40, and can fire again after healing to 50. The simulator completes reactions before the next strike. Use EVENT_AMOUNT for the actual HP change, including capped lethal damage.

#### When a status ends

Use `STATUS_ENDED` with `side = TARGET` for reactions on the holder. Set `self_end_only` on a status to react only to its own departure. Leave it off to observe other statuses on the holder too. Select a status to filter by ID. All five end reasons fire the trigger. Use the reason for diagnostics only.

| Reason | Example |
| --- | --- |
| EXPIRED | The timer runs out after its final tick. |
| CONSUMED | A hit spends Mark, a skill spends an ailment stack or an empowerment spends its final use. |
| DEPLETED | Guard absorbs damage and is spent. |
| CLEANSED | Cleanse removes a stack. |
| REPLACED | A different stance takes over. |

Each removed instance fires once. Its rules run first, followed by the holder’s remaining listeners. They see the status already removed. Guard and Mark update stats immediately. Their end reactions run after the hit commits and before the next strike. A counterattack can stop later strikes. Refresh, partial uses, death, cleanup and checkpoint restoration produce no general end event.

The dedicated stance hooks and the empowerment hook still fire independently. For a two-use empowerment, expect two `EMPOWERMENT_CONSUMED` events and one `STATUS_ENDED` if both uses are spent.

If a reaction removes or refreshes an incoming status, the superseded application skips outstanding application and stance-start hooks. On expiry, an absent original caster leaves the actor role unavailable. Holder reactions can still run. On consumption or cleansing, the acting unit remains the event actor.

#### Conditions on reactions

Set `TriggeredReaction.condition` to a `CombatCondition`. The existing event filters and this condition must all pass before the rule spends a use or starts its cooldown. Conditions read live values when the listener runs. Keep per-hit snapshots for on-hit branches.

For example, give a defensive passive `DAMAGE_TAKEN`, side TARGET and recipient OWNER. Set the condition to ALL with two comparisons.

- Choose OWNER and HP_RATIO below 0.4.
- Choose ACTOR and STACKS of Poison at least 3.

The passive can then grant Guard when the injured hero has less than 40% health and the attacker has three or more Poison stacks.

Each input can select the listener owner, event actor, event target, status source or original action target. The status source comes from the listening status, or from the event’s status for a passive. Without an action the original target defaults to the event target. Default subjects retain the caster flag. Paid costs and event amounts belong to the action or event and use the default subject.

A missing source cannot satisfy a comparison, even inside NOT. A separate branch in ANY can still match. Explicit subjects are only available to trigger conditions.

### Conditional effects on a hit

Use [ConditionalEffect](../combat/effects/conditional_effect.gd) in `HitEffect.on_hit` to run a list of effects if the hit qualifies. The skill can still fire for its base effect when the condition fails. A miss or block skips the whole list. See [the nine example graphs](../tests/fixtures/combat_mechanics.gd) and [their simulator tests](../tests/combat_mechanics_test.gd). They are test fixtures outside the playable catalog.

| Check | How to configure it | Example |
| --- | --- | --- |
| `PRIOR_STACKS` | Set `status` and `minimum` (default 1). The hit records each target's counts before reactions. | Forked Cut adds two Bleed, then one more if Bleed was already present. |
| `PRIOR_ABSENT` | Set `status`. The branch runs only if the target had zero stacks before the hit. | Reward the first application of Poison. |
| `EMPOWERED` | Leave `status` empty. Test the grants recorded at action start. | Oathhammer stuns once even when two grants matched. |

For `PRIOR_STACKS`, set `consume` to spend up to the threshold you set. Zero preserves the status. A positive cost removes exactly that many of the newest matching ailment stacks before running the branch. If too few remain, the branch spends nothing and skips its effects. Flashover uses `minimum = 1` and `consume = 1` for Freeze. The combat log records `STACKS_CONSUMED` separately from cleansing.

### Hit order and ailment triggers

1. A hit snapshots status counts on the recipient. `HIT_ATTEMPT` and `HIT_RESOLVED` keep their existing order.
2. A landed hit runs its own on-hit effects. Each successful stack application dispatches `STATUS_APPLIED`.
3. `AFTER_HIT` runs after a landed hit when the attacker survives. Healing the attacker works on a killing blow. Effects aimed at a defeated enemy are skipped. Adder's Patience uses side `ACTOR`, recipient `TARGET`, tag `attack` (includes basics), `once_per_action = true` and `activation_limit = 2`. A sweep spends one use on the first eligible target.

For Salt the Wound, attach a `STATUS_APPLIED` rule to the curse with side `TARGET`, source `STATUS_SOURCE` and recipient `OWNER`. Choose `ailment_source` on the rule.

- `CASTER` accepts an ailment from the current source of the listening status, or the owner of a passive. Unknown sources cannot match.
- `HOSTILE` accepts an ailment from any opponent of the affected unit. The check runs on the application event at that unit.
- `UNFILTERED` preserves the general status hook, including non-ailments.

Use [IndirectDamageEffect](../combat/effects/indirect_damage_effect.gd) for an immediate payout. It respects invincibility, bypasses armor and Guard, and records `INDIRECT_DAMAGE` in the log and damage meter. It cannot generate a hit reaction or weapon adrenaline.

Enable `once_per_action` to let each listener spend one use per originating action. An event without an action cannot spend this use. Separate cursed enemies each get their own check. Enable `preserve_on_refresh` to keep a rule's use count and cooldown by key when a new application refreshes the timer and updates the caster. Other rules reset on refresh. Checkpoints retain counters and remaining durations. The per-action record ends with the action.

### Stance endings and stun

Attach `STANCE_ENDED` to the outgoing stance itself. Add the `EXPIRED` condition for natural expiry, `REPLACED` for a manual swap, or omit both to handle either exit. Death, cleanup, same-stance refresh and checkpoint restoration grant nothing. Existing external listeners on `STANCE_EXPIRED` still run only on natural expiry. Leave duration scaling empty for a fixed duration.

For Coiled Spring, put Guard beside the stance in the self skill. On natural expiry grant a skill-only empowerment requiring `attack` and `damage` with `DAMAGE` ×2. This excludes basic attacks.

For stun, set `StatusDefinition.stuns` and a positive duration. Apply the status through `ApplyStatusEffect`. A successful application interrupts an unfinished attack or cast and triggers the usual interrupt reactions. An action due on the current tick completes. During stun, the unit cannot start actions or issue new orders. Existing orders wait and are checked again on expiry.

### AI setup and targeting

Use [EquippedSkillCondition](../combat/ai/equipped_skill_condition.gd) to check the caster's own slots for a compatible skill, even while it is cooling down. Basic attacks never qualify. Require `spell` for Bank the Flame or both `attack` and `damage` for Coiled Spring. Combine with the usual missing-status or no-stance conditions.

For Winter's Debt, put a `TargetRanking` of kind `MISSING_STATUS` referencing Freeze before the focus ranking. When every legal target is frozen, focus and formation order break the tie. Use a `CombatConditionAdapter` requiring zero Freeze stacks when the skill should skip those targets entirely.

### Passive skills

Each profession references a Resource in `content/passives/`. Give it an ID, title, description and a list of [TriggeredReaction](../combat/definitions/triggered_reaction.gd) Resources. Assign each rule a unique stable key, hook, side, source, recipient, conditions and ordered payloads. A description placeholder such as `{amount}` uses the first payload's display amount from the rule keyed `amount`. See [Opening Shot](../content/passives/opening_shot.tres) for a successful interrupt that checks and applies the same Mark definition.

For source and recipient roles, OWNER refers to the listener, ACTOR to the event source, TARGET to the current recipient and ORIGINAL_TARGET to the activation anchor. STATUS_SOURCE resolves the applying combatant when present in this battle.

Status reactions scale with the original caster’s prepared ranks, which persist through a save. Passive reactions use the passive owner’s ranks. When adding a custom `StatusBehavior`, implement `listens_to(hook)` for the events it handles. Return false for every hook if it only implements periodic updates or mitigation. This keeps unrelated events from spending the reaction budget.

The same rules work in StatusDefinition.reactions. Zero cooldown means no delay. Zero activation limit means unlimited uses. Each matching event starts cooldown and spends one activation before running its effects. Independent stacks own independent counters. See [Measured Recovery](../app/dev/examples/measured_recovery.tres) for a two-use rule.

### Next-action empowerments

1. Create an EmpowermentDefinition with a unique status ID, title, description, optional duration, positive uses and an action scope. Choose required and excluded tags from GameplayTag or supply explicit skill classifications. Select skill types explicitly. Damage and healing tags follow effects. Weapon timing and instant timing remain separate tags.
2. Add EmpowermentModifier Resources. A 20% increase uses INCREASED with 0.2. A two-energy discount uses ENERGY with FLAT and −2. Penetration uses a fraction of armor ignored. See [Focused Casting](../app/dev/examples/focused_casting.tres) and [Prepared Strikes](../app/dev/examples/prepared_strikes.tres).
3. Assign the definition to GrantEmpowermentEffect.status. Place that effect in a skill or reaction. Register the definition with the active catalog for checkpoint restoration. Development examples use only the Sandbox registry.
4. Set an EMPOWERMENT_CONSUMED reaction to listen for successful consumption. Its CONSUMED condition can restrict the rule to a referenced grant. The context retains the accepted action and the grant's source.

Each matching grant spends a use at action start. Previewing or queuing spends nothing. For one reaction per completed empowered action, use `ACTION_RESOLVED` with condition `EMPOWERED`. The per-grant consumption hook fires earlier and may fire several times.

For Bank the Flame, use the `spell` tag and a single `ENERGY_REFUND` modifier with operation `FLAT` and value `0.5`. The caster pays the full adjusted cost first. On completion, combine refund fractions up to 100%, multiply by the actual payment, round down once and respect maximum energy. A 12-energy Fireball returns 6 across all targets. A discounted 11-energy cast returns 5. Free, canceled and interrupted actions return zero. A completed miss still qualifies.

For nested effects implement children() and links(). Use occurrences() to display each authored occurrence and all_effects() for identity-based tuning. ScalableValue owns the base value, unit, parameter role, rule and setter. Use prepared(ranks) for player and Sandbox tuning. Call private_copy() before other mutations. Use a unique nonempty key for any effect referenced by scouting.

PartySetup reconstructs passive copies from their origin and saves the equipped hero-to-copy mapping. Expedition recruitment grants one copy per recruit and the first boss grants the starter's copy. During restore, the roster and completed bosses establish which copies are available. Save an empty mapping when no passives are equipped. Tests use probes and forced outcomes to verify these interfaces.

## Validation and verification

Run from the project root with the installed Godot 4.8 console executable.

~~~powershell
$godot = 'C:/projetos/godot/Godot_v4.8-stable_win64.exe/Godot_v4.8-stable_win64_console.exe'
& $godot --path . --headless --editor --import --quit
& $godot --path . --headless --script tests/run_tests.gd -- --suite=extensibility
& $godot --path . --headless --script tests/run_tests.gd -- --suite=combat_mechanics
& $godot --path . --headless --script tests/extensibility_scene_test.gd
~~~

The main entry validates the default catalog before creating the setup. Validation reports the Resource path and field or missing reference. The full test command and scene checks are listed in [Code architecture](CODE_ARCHITECTURE.md#verification).
