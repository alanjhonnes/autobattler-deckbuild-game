# Skill and VFX editor compatibility audit

**Decision for phase 1.** A native Godot editor plugin can use the existing resources for authoring, validation, description generation and sampled visual previews. Prototype that path first. Keep actual AI decisions, battle execution and full playback in the runtime. No split into parallel gameplay and editor resource classes is justified by these tests.

Tested with Godot 4.8 stable `6b1d9928d` against `42cda89`. Phase 1 used disposable project copies. Phase 2 adopted the audited annotations permanently. See [shared workbench infrastructure](WORKBENCH_INFRASTRUCTURE.md) for the editing and saving API.

## What worked

| Check | Observed result |
| --- | --- |
| Unmodified editor | Nested HitEffect and ApplyStatusEffect reported `has_method("children")` but rejected the call. |
| Selective editor execution | 96 skills, 56 statuses, 90 collectible rules and 96 visual files yielded the same comparison digest as runtime. The probe traversed effect occurrences, descriptions, tags, scaling text, status summaries, AI conditions, rule text, phase lifetimes and component scripts. |
| Catalog | Adding the catalog itself as a 339th record exposed further dependencies. The final selection ran the whole catalog validator with no script or validation errors. |
| Draft construction | Created a hit group with Poison and 25% caster recovery, used the same group twice, saved under .godot and reloaded ignoring the root cache. Both occurrences still shared one group. External Poison and Fireball visual references still matched. |
| Rank preparation | Weapon of Justice at Valor 4 produced 16 seconds. The source duration override stayed unchanged. |
| Invalid drafts | A hit group missing its producer and a trail in a non-projectile phase both failed their respective checks. |
| Visual sampling | At halfway, the ring paint callback received radius 93.75. Fireball traced to (100, −38) between (0, 0) and (200, 0). These are geometry checks using a recording callback, without GPU rendering. |

The digest covers selected outputs. Original and final annotated runtime suites each passed 6,565 checks with zero failures and identical printed battle results. Headless editor shutdown emitted RID and ObjectDB leak diagnostics, also seen in the original editor probe. A long-lived plugin still needs a lifecycle test.

## Where to draw the boundary

Phase 2 enabled the 103 scripts from the successful probe, including two already annotated. This is a tested set, not a proven minimum. The [harness](../tools/audit_editor_compatibility.ps1) now runs against the actual project with no added annotations.

- **Skill forms** need live instances for effect bases and subclasses, nested conditions, queries, scalable parameters, formulas, status behaviors, reactions and AI resources. Keep PriorityAI and combat/simulation outside. Testing SkillRule descriptions does not exercise decisions.
- **Visual forms** use SkillVisual, presentation cues, phases, projectile profiles, components and VisualEffectContext. Phase 4 also enables EffectCanvas, VisualEffectRuntime, VisualEffectBudget and the BattleEvent data object for the [sampled preview](../addons/skill_workbench/preview_frame.gd). Phase 5 enables the data-only visual dispatcher and contact profile helper. The [cue sampler](../addons/skill_workbench/event_preview.gd) supplies synthetic events to an isolated dispatcher. The simulator, audio and VFX Lab run only in game mode. [Open VFX Lab](../tools/preview_vfx.gd) reads a temporary snapshot under .godot and removes it after loading. Static tag, stat and insignia helpers stay unchanged.
- **Publication** reaches beyond skills. [ContentCatalog.validate()](../combat/definitions/content_catalog.gd) calls weapon and encounter validation, scouting references, profession passives, loadout and progression methods and reads computed combatant equipment. Those dependencies are part of the selection.
- **False positive to guard against.** With WeaponDefinition outside the selection, catalog validation raised a missing-method error yet returned an apparently clean result. Even the digest and process exit code agreed. The harness checks script errors independently. Never accept an empty error list alone.

## Integration checklist

1. Use the shared draft owner with explicit shared-file boundaries, undo and change notifications. Clone local resources with alias preservation. Use isolated copies for scaling. A successful one-file round trip does not cover coordinated status, visual, phase and AI writes.
2. Validate incomplete graphs before description or drawing. For instance, [HitEffect.describe()](../combat/effects/hit_effect.gd) immediately calls its producer. Return field-specific errors for missing children, illegal contexts and cycles. Use the [four invalid examples](SKILL_WORKBENCH_ASSESSMENT.md#3-validate-where-a-mechanic-is-used) as regression fixtures.
3. Give the preview an explicit clock, anchors and drawing adapter. [RingEffect](../combat/view/vfx/ring_effect.gd) calls a canvas helper and [TrailEffect](../combat/view/vfx/trail_effect.gd) requires a ribbon renderer. Reuse the [VFX Lab](../app/dev/vfx_lab.gd) for full playback with a draft profile injected before binding. Reset playback state on replacement. Verify real rendering, cue dispatch, lights, budgets, audio and scrubbing separately.
4. Before shipping a plugin, exercise editor restart, script reload, undo, cancellation and repeated open/close. Check that no shared asset was dirtied and no preview nodes or signals survive disposal.

## Repeat the experiment

From an imported project root in PowerShell 7, run the following commands.

~~~powershell
.\tools\audit_editor_compatibility.ps1
Godot_v4.8-stable_win64_console.exe --headless --path . --script tests/run_tests.gd
~~~

The harness imports the project and compares the same [probe](../tools/editor_compatibility.gd) and workbench tests in runtime and editor mode. It checks both log files for script errors. Scratch files and logs live under .godot. The regular test suite also exercises the workbench controls. Run `Godot_v4.8-stable_win64_console.exe --headless --path . --script tests/visual_runtime_test.gd` for the full Lab playback checks.
