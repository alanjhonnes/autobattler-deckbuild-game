# Flexible game systems refactor

## Assessment

The simulator and composable SkillEffect boundary were useful foundations. The strongest coupling came from title-based identities, code-owned content registration, weapons stored on professions, positional scaling paths, four separate status representations, repeated target branches, and ID/title-based presentation.

| Area | Refactor |
| --- | --- |
| Content | Typed catalog and reusable AI presets replace preload lists and named-skill setup patches. |
| Identity | Definition, hero-instance, acquired-copy and equipped binding identities are distinct. Events carry IDs and display snapshots. |
| Equipment | WeaponDefinition and shared requirement queries replace profession-owned weapon strings/timing. |
| Scaling | Field-owned AttributeScaling and per-effect level/enemy hooks replace index paths and concrete-type scaling switches. |
| Statuses | StatusDefinition/StatusInstance and behavior modules unify ticking, mitigation, cleansing and modifiers. |
| Targeting and AI | TargetSelector is shared by automatic/manual selection and previews; conditions/rankings compose rules. |
| Presentation | Actor, weapon, skill/icon and formation profiles replace content-name inference. Modules describe themselves. |
| Verification | Authored fixtures and a new effect-module fixture prove extension through the shipping runtime and real scenes. |

## Original migration decisions

- Compose reusable behavior modules in Godot Resources. New mechanics can add focused typed code modules.
- Refactor current content and test future extension points. Full playable passives, stances, dodge, skill-copy acquisition and expanded run loadouts remain separate work.
- Use a new save format and start fresh. Version 2 uses a new path; legacy files are not migrated or overwritten.
- Retain current combat values and supported participant counts. Fixed ticks, roster tie order, locked recipients, mitigation order, independent stacks and action lifecycle remain regression contracts.
- Keep the simulation independent of scenes and avoid an autoload or general visual logic language.

## Implementation sequence

1. Establish IDs, catalog registration, authored presets and validation.
2. Separate persistent instances, event identity and version-2 saves.
3. Introduce independent weapons and loadout policies.
4. Replace positional scaling and give progression/schedule values clear owners.
5. Unify statuses and define hit/application results and bounded synchronous hooks.
6. Share targeting and compose AI conditions/rankings.
7. Migrate profiles, descriptions, scouting and formation presentation.
8. Add executable extension examples and document authoring.

See [Code architecture](CODE_ARCHITECTURE.md) for ownership and execution contracts, and [Content authoring](CONTENT_AUTHORING.md) for the complete example.

## Original validation evidence

The pre-refactor baseline passed 391 simulation checks, 118 effects checks, and battle/menu/inspection scene checks. Automatic adventures won all 80 fights at starting levels 1, 10 and 20. During migration, all three practice encounters matched the captured baseline event history and final health.

The new extension suite covers definition validation, unknown references, duplicate IDs, repeatable hero/copy identity, new-schema checkpoints, effect reordering/shared scaling, category cleansing, modifier removal, prevented hits, module-owned descriptions and action/buff hooks. The extension scene check covers authored rendering/status labels and eight working command slots.

Run the full commands in [Verification](CODE_ARCHITECTURE.md#verification) when changing these boundaries.


### Final checks

- Simulation runner: 438 checks, zero failures, including 47 extension checks.
- VFX scene: 118 checks, zero failures.
- Battle, menu/save/resume, inspection, and extension scene suites passed.
- Native D3D12 Forward+ extension capture: six checks, zero failures; enemy equipment and status labels were visually inspected.
- All three practice encounter event histories and final health matched the captured baseline.
- Automatic adventures still won all 80 fights from levels 1, 10 and 20 with the same time/damage/healing totals.
- Every GDScript has its UID file, and git diff --check passed.

The editor import returned success without GDScript parse errors. It still logs the same Windows safe-save warning observed before the refactor. Headless runtime suites and the native Forward+ capture completed without script errors.

## Combat effects follow-up

The earlier effect context held one mutable damage value. A later hit or a different recipient could overwrite it before completion. Repeated effects could also be tuned more than once, and an externally referenced child could leak tuning into another build. Title comparisons could interrupt the wrong cast bar. A skill ID could not distinguish two equipped copies for Afterglow.

The follow-up adapts the action snapshot, generation-checked consumption and per-application trigger counters from `skill-node-roguelike-rpg`. The autobattler keeps its own fixed 60 Hz clock, locked formation targets, impact-time weapon and armor calculation, and slot-based cooldowns. The implementation uses typed Resource payloads for all six passives and Arcane Renewal. The old specialized drain and strike scripts are retired.

Production status IDs must be registered for checkpoint loading. Sandbox examples use a separate skill registry. Existing saves without trigger counters or a binding use defaults, and older stances retain the skill-ID exclusion fallback. See [current combat contracts](CODE_ARCHITECTURE.md#effects-statuses-and-reactions) and [authoring examples](CONTENT_AUTHORING.md#next-action-empowerments).
