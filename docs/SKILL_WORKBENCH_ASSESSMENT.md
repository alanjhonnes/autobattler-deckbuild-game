# Skill Workbench readiness assessment

**Recommendation.** The [phase 1 audit](EDITOR_COMPATIBILITY.md) demonstrated selective `@tool` execution on Godot 4.8. Prototype a native editor main screen using the existing combat resources. Keep full simulations in the runtime. Prove two skills can be authored and saved safely before building out the [full workbench](SKILL_WORKBENCH.md).

This is a proposal against `42cda89`. The [authoring guide](CONTENT_AUTHORING.md) describes current behavior. No combat rules, skill types or file formats need to change to get started.

## What the catalog needs

I loaded [the catalog](../content/catalog.tres) in Godot. Its validator returned no errors. The following counts overlap. For skill counts, I inspected each skill's direct graph with `all_effects()`, including nested branches, counting a skill once per row.

| Observation | Consequence for the tool |
| --- | --- |
| 96 skills, 56 statuses, 90 collectible rules | Keep skill identity, status identity and player availability separate. |
| 4 skills have no explicit type, 4 have multiple, 17 inherit additional types | Support blank starts and composition. A single-choice type wizard would lose information. |
| 62 skills apply an external status, 23 apply a status with reactions | Make status and reaction editing part of the first complete workflow. A skill-only editor stops at the most interesting part of many skills. |
| 18 skills apply a status with `description_values` | Preserve references shared between mechanics and text. Preview stale or unbound descriptions. |
| 72 of 90 collectible rules have conditions | Give AI a visible section alongside targeting. |
| Across direct **and reaction** graphs, 5 of 22 effect scripts have no global class name | Register editors by concrete script, with a base-script fallback. A `class_name` scan misses [stances](../combat/effects/stance_effect.gd), scaled buffs, cleansing heals, party effects and adrenaline gain. |

## Decide where the tool runs first

A headless editor probe on Godot 4.7.2 read Venom Strike's hit group and Weapon of Justice's status link. On both nested effects, `has_method("children")` returned true and the call failed on a placeholder instance. [SkillDefinition](../combat/definitions/skill_definition.gd) and [SkillTypeRegistry](../combat/definitions/skill_type_registry.gd) use `@tool`, but the nested scripts do not. Even type validation traverses those scripts.

A temporary editor save of Venom Strike loaded in a separate runtime, validated, retained the original Poison reference and described 100% weapon damage plus 5 seconds of Poison at 10/s. The serialized file also gained default subresources. This one example establishes neither lossless editing nor clean diffs.

I repeated the nested method probe on Godot 4.8 stable (6b1d9928d). Both effects still reported the method present but rejected the call as a nonexistent function. The save and reload check above used 4.7.2.

| Approach | Trade-off |
| --- | --- |
| **Run a dedicated Godot scene from the project** | Shortest path to real constructors, validation, tooltips, AI and simulation. Keep it developer-only, isolated from saves and progression. Handle undo, file conflicts and editor refresh explicitly. |
| **EditorPlugin main screen** | Preferred after phase 1. Selectively enable authoring methods on nested resources. Keep simulation in a separate runtime and ignore results for obsolete draft revisions. |
| **Inspector customizations** | Useful for isolated fields. Nested ownership, cross-file edits and execution order would still need a document view. |

Build the editing operations independently of the screen. Avoid marking the combat dependency tree `@tool` merely to obtain previews. For an embedded UI, a small request such as “insert this recipe at this slot” can return a revision, display rows and problems. Keep canonical resources in one runtime. Avoid implementing combat semantics again in the plugin.

## Four changes to make before building many forms

### 1. Define one editable document across files

Open a skill with its associated rules, applications, linked statuses, reactions and visual references. Discover references through the catalog and actual resource links. Matching filenames are a convenience only. Distinguish **this application** (stacks, duration override, potency and carried types) from **the status definition** (default duration, stacking, modifiers, behaviors and reactions).

- Keep originals out of the edit session. Clone local subresources with an identity map so two uses of one parameter remain linked. Lock external dependencies by default. Show their users and offer **Link existing**, **Create new**, **Fork for this skill** or a deliberate shared edit. Four skills directly apply Poison. A fork also changes which queries match, so review dependent conditions, AI, descriptions and visuals.
- [`private_copy()`](../combat/definitions/skill_definition.gd) deeply duplicates external resources for simulation. Saving that graph can turn shared dependencies into private copies. Also, `prepared({})` returns the original. Run previews against isolated data and keep rank changes out of authored values.
- Track a selected occurrence separately from the referenced object and stable gameplay keys. Editing a shared value, unlinking one occurrence and removing a row are different undo operations. Preserve existing file UIDs, IDs, effect keys used by scouting and reaction keys used by counters. Issue fresh file identities on duplication.
- Distinguish **save draft**, **save validated files** and **register**. Keep incomplete drafts out of live content. Stage only edited files, reload them together, check aliases and external paths, and validate a [catalog](../combat/definitions/content_catalog.gd) with references rebound to the staged objects. Check disk changes before writing and restore prior files on partial failure. Skip no-op saves. Review new statuses, AI rule, collectible, reserve, unit priorities and discovery changes explicitly. Registration should never grant starting knowledge by accident.

### 2. Describe editable slots and execution context

Add a small descriptor per compound script. Record the exported property, allowed children, cardinality, order, recipient, gate and values available to children. Use it for insertion menus, drag validation, breadcrumbs and explanations. Compare the descriptor's child order with `children()` in tests. Preserve `occurrences()` for repeated uses and `all_effects(true)` for unique traversal and existing preview binding order.

| Path | What the editor must explain or constrain |
| --- | --- |
| `SkillDefinition.effects` | Runs once per primary recipient. A later top-level [TargetedEffect](../combat/effects/targeted_effect.gd) can still reach living recipients after a lethal hit. |
| [HitEffect](../combat/effects/hit_effect.gd) | One hit producer. A landed hit opens `on_hit` for a surviving target. Positive HP damage opens `on_damage_self` for the caster, including a kill. A later root sibling has no such hit result. |
| `ConditionalEffect.effects`, `InterruptActivationEffect.on_interrupt`, `MultiHitEffect.strike` | Show the gate. Distinguish pre-hit stack counts from current state. Repeat accepts one DamageEffect or HitEffect and caps at 64. |
| `TargetedEffect.effects` | Show original recipient, new recipients, eligibility filter, optionality and formula snapshot source. Warn when three primary targets each select three allies and produce nine applications. Offer a single anchor as in [Stand Together!](../content/skills/stand_together.tres). |
| [AilmentOperationEffect](../combat/effects/ailment_operation_effect.gd)`.destination` | Conversion requires one application of a different timed ailment, one stack. Other operations prohibit this slot. |
| `ApplyStatusEffect.status → reactions[] → effects[]` | Cross a file boundary and then an event boundary. Expose hook, owner side, source, recipient, tag subject, filters, count scope, refresh policy, cooldown and limits. Keep reaction payloads separate from direct activation and type requirements. |

A consumed count belongs to an [effect context](../combat/simulation/effect_context.gd). Linked branches copy it on entry. A write in a child does not update its parent. The [reaction dispatcher](../combat/simulation/reaction_dispatcher.gd) creates a fresh payload context for each top-level reaction effect. Warn if a formula expects a spend from a sibling that cannot supply it. Preserve these semantics.

### 3. Validate where a mechanic is used

Current validation catches many invalid fields, references and type conflicts. [Graph validation](../combat/definitions/skill_definition.gd) checks each effect object once. The same object can appear in two places with different inputs. Add an occurrence-level pass, keeping structural checks by identity. Run null and cycle checks before description generation. A missing child can currently be reported as a cycle.

I replaced the effects on a private Fireball copy for the first three checks and built an isolated reaction for the fourth. All four returned empty validation errors. The consequences below follow from the resolver code.

| Accepted configuration | Consequence and proposed diagnostic |
| --- | --- |
| Root [HealEffect](../combat/effects/heal_effect.gd) using `HIT_DAMAGE_PERCENT` | No hit result, so no heal. Offer the caster branch of a hit group. |
| Root [ConditionalEffect](../combat/effects/conditional_effect.gd) checking prior Poison stacks | No hit snapshot. Offer an on-hit branch or a current-state condition, explaining the timing difference. |
| Root [ConsumeStatusEffect](../combat/effects/consume_status_effect.gd) with `triggering_only` | Rejects activation. Offer a query or move it into a status reaction. |
| [TriggeredReaction](../combat/definitions/triggered_reaction.gd) with `ACTION_RESOLVED` and `LANDED` | The event passes an action. The filter expects a HitResult. Offer a hit hook. |

Return a code, severity, occurrence path, field, contributing rules and possible fixes. Keep current string validators as a compatible projection as checks migrate. Block publication for guaranteed failures. Warn for ambiguous outcomes such as repeated party effects, a possibly zero spend or an AI rule that finds no target in one scenario. Allow editing throughout. Check standalone ID and title before registration since the catalog currently handles those checks.

### 4. Compose forms from types and mechanics

Keep the [13-type table](SKILL_WORKBENCH.md#type-guided-creation-and-conversion). Separate three concerns so the author can customize the result freely.

1. **Types supply constraints.** Resolve the explicit mask and its parents together. Extract reusable facts about timing, costs, target and required direct effects from existing validation, including the stance check in SkillDefinition. Show the reason for each constraint. Test both exported flag lists against the registry's append-only bit order. Spell plus Signet has incompatible costs. Seal plus Curse is valid and implies Spell.
2. **Recipes supply editable defaults.** Offer choices such as weapon hit, cast attack, timed modifier, trigger on hit, spend statuses or advance cooldowns. A recipe creates ordinary resources once. [Blinding Shot](../content/skills/blinding_shot.tres) is a cast Attack. Signet constrains costs and leaves the mechanic open. Changing a type should show a reversible diff and preserve unrelated branches and dormant data.
3. **The actual graph supplies the controls.** Reopen existing skills without guessing which recipe created them. Reuse editors for parameters, conditions, queries, selectors, modifiers and reactions. Preserve unrecognized scripts and exports. Fall back to a read-only row when generic editing could misrepresent a specialized script. A new behavior outside the existing hooks still needs code.

Show the difference between explicit types, inherited types, effective action tags, carried status types and status category. A reaction can inspect the action, the affected status or its source skill. Show the effective replacement group from [StatusDefinition](../combat/definitions/status_definition.gd). An empty carried-type override differs from inheritance.

Use [scalable bindings](../combat/definitions/scalable_value.gd) for roles and units. Add property and mode metadata where those are insufficient. For example, hit-based healing uses a percentage despite its count binding. Label duration −1 as **Inherit** with the effective seconds. Limit formulas to supported inputs. [Venom Strike](../content/skills/venom_strike.tres) uses the shared periodic rate. [Apply Poison](../content/statuses/apply_poison.tres) uses a plain status application with its own potency and a duration shared with the tooltip. A rule based solely on the status ID would disable a legitimate control.

## What a complete form should feel like

Choosing **Imbuement → Every Nth hit** should allow an author to recreate [Weapon of Justice](../content/skills/weapon_of_justice.tres) without opening another Inspector.

| Form section | Visible choices for this example |
| --- | --- |
| Cast | Imbuement implies Spell and Enhancement. One ally, 8 energy, 1.5 s cast, 20 s cooldown. |
| Lasting benefit | Create a [15 s buff](../content/statuses/weapon_of_justice.tres). Show the imbuement slot and duration scaling. |
| Trigger | Owner lands an Attack. Every third qualifying hit across all targets. Show the difference between global and per-target counters. |
| Result | Apply one Blind to the hit target for 4 s. Explicitly carry no skill types onto Blind. Keep the existing Blind definition linked. |
| Automatic use | [Require an open imbuement slot and prefer faster weapons](../content/ai/weapon_of_justice.tres). |
| Review | Show resulting skill, status, rule, linked visuals, generated tooltip, discrepancies with authored text and proposed registration changes. |

Keep **Can cast**, **When AI uses it**, **Who AI prefers** and **When an effect runs** separate. Use [ActionRules](../combat/simulation/action_rules.gd), [SkillRule](../combat/ai/skill_rule.gd) and the [inspection policy](../app/dev/inspection_policy.gd) to explain a sample actor, slot and target. Suggest AI presets with their assumptions visible. A required secondary recipient already gates activation. The [cooldown condition](../combat/ai/cooldown_need.gd) for Signet of Discipline inspects root effects and flat seconds. Moving the effect under a branch or switching to percentage adjustment requires review. Avoid promising AI coverage based on type alone.

## Delivery order and decision points

| When | Deliverable and acceptance test |
| --- | --- |
| **Before layout work** | Choose execution host. Prove load, create, edit, validate, preview, undo and reload on disposable copies. Cover a new nested default, an external status, a shared parameter and a repeated effect. Opening and closing makes no file changes. |
| **First usable version** | Implement the shared document, slot and diagnostic operations with just the forms needed for [Leeching Venom](SKILL_WORKBENCH.md#first-authoring-session) and Weapon of Justice. Test miss, zero damage, lethal recovery, counter scope, inherited types, AI rejection and preference. Confirm the four invalid cases above are localized, including a shared heal in both valid and invalid locations. |
| **Before enabling publication** | Browse all 96 skills without losing unknown data. Verify staged catalog validation, duplicate IDs, broken links, canceled edits, external changes, partial-write recovery and save/reload equivalence. Compare against [type](../tests/skill_types_test.gd), [scaling](../tests/skill_scaling_test.gd), [dynamic skill](../tests/dynamic_skills_test.gd) and [combo](../tests/skill_combos_test.gd) fixtures. |
| **Then expand** | Add remaining recipes, interaction search and isolated [sandbox](../app/dev/sandbox_setup.gd) scenarios with a draft rule. Use the real resolver for observed outcomes. Label hypothetical branch explanations separately. Defer a free-form node canvas, VFX authoring and automated balance suggestions. |

The first milestone succeeds when someone can build both examples, predict who gets each effect and why the AI acts, inspect every file that would change, and undo the edit without altering any linked source.
