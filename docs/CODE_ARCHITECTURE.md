# Code architecture

Open this project in Godot 4.8 and press **F5**. Configure the practice party, start an 80-fight adventure or choose **New Expedition**. Esc opens the menu, Space pauses, and the speed button selects 1× or 2×. R restarts Adventure. Expedition disables manual battle restarts.

Use [Game design](GAME_DESIGN.md) for confirmed gameplay decisions, [Content authoring](CONTENT_AUTHORING.md) to extend the game, and [Refactor notes](REFACTOR_NOTES.md) for the assessment and migration decisions.

## Responsibilities

| Path | Owns |
| --- | --- |
| app/ | Screen composition, save I/O, battle phase transitions, inspectors |
| party/ | Persistent hero/skill-copy identity, preparation, equipment, builds, route progression |
| expedition/ | Seeded world, routes, corruption, encounter assembly, roster, run and profile storage |
| combat/definitions/ | Typed read-only Resource contracts and catalog validation |
| combat/effects/ | Effect operations, descriptions, validation, status behavior modules |
| combat/ai/ | Composable conditions and ordered target rankings |
| combat/simulation/ | Mutable state, fixed-tick execution, legality, outcomes and synchronous reactions |
| combat/view/ | Rendering state and value-only historical events |
| content/ | Catalog, units, skills, weapons, professions, statuses, AI and visual profiles |
| tests/ | Shipping-runtime checks, real scenes, and isolated extension fixtures |

Keep scenes beside their scripts. Use typed GDScript, snake_case names, PascalCase classes, and UPPER_SNAKE_CASE constants. Commit generated script UID files. Do not introduce an autoload by default; compose services at their nearest common parent and document any exceptional independent lifetime.

## Ownership and identity

~~~text
Main -> menu / party editor -> PartySetup.snapshot()
Battle -> BattleSimulation
  BattleState -> CombatantState -> UnitSkillLoadout -> SkillSlotState
  SkillRule conditions/rankings + TargetSelector -> ActionRules
  ActionEligibility -> ActiveAction + ActionExecutionModifiers -> ActionResult
  BattleContext -> EffectContext -> SkillEffect / HitResult
  EmpowermentRuntime -> EmpowermentState
  StatusInstance -> StatusBehavior -> controlled context operations
  ReactionDispatcher -> ReactionState / synchronous CombatReaction hooks
  value-only BattleEvents -> view / metrics
~~~

Definitions, conditions, effects, and profiles are shared and read-only during a fight. Private build/battle copies hold evaluated tuning. Unit, slot, action, status-instance, and aftercast objects hold mutable values. The simulator never depends on scene nodes, UI callbacks, animation, or a global event bus.

Definition IDs identify content and are separate from titles. PartySetup assigns persistent hero instance IDs and SkillCopy IDs, including distinct identities when a definition repeats. Its rules dictionary is indexed by copy ID, not by definition ID. Formation, ownership, bars, and manual reservations use those instance/copy identities.

Current practice still offers one initial copy per available skill. The model and tests support multiple copies without shipping an acquisition feature. UnitSkillLoadout supplies independent timers per equipped binding. Route carry uses hero instance ID and binding ID; basic attacks use an explicit basic binding. Battle-local integer roster IDs remain the target/focus/event references within each encounter.

## Authored content and rules

[ContentCatalog](../combat/definitions/content_catalog.gd) explicitly registers definitions and reserve AI presets. [catalog.tres](../content/catalog.tres) is the practice composition root; adding a file to a directory does not automatically make it available. Setup accepts an injected catalog for fixtures and other compositions.

Validation checks identities, required references, timing/costs, scaling, status behavior, AI conditions, scouting parameters, and progression data. Main validates before creating the initial setup. Diagnostics identify the authored Resource and the offending field/reference.

[WeaponDefinition](../combat/definitions/weapon_definition.gd) owns weapon identity, timing, drawing shape, ranged flag, tip and attack visual. Professions refer to permitted/default weapons. Build.weapon_options and SkillDefinition.requirement provide the same equipment rules used by setup, restore, and action legality. Changing weapons or professions releases incompatible skills and their manual reservations. ContentCatalog.playable indexes registered hero templates by primary ID. PartySetup.set_primary installs the selected template under the original instance key and fills open slots from unclaimed starter copies. Adventure locks primary selection at departure.

[LoadoutPolicy](../combat/definitions/loadout_policy.gd) owns active-slot capacity. The practice Resource remains five; command controls and routing use the policy. [FormationProfile](../combat/definitions/formation_profile.gd) and actor rank data own presentation placement for currently supported battles. The documented three-unit party cap remains.

[Progression](../party/progression.gd) owns level budgets, rank prices, HP gains, fight schedule, camps and enemy growth. Its data is in content/progression.tres. CombatantDefinition.attack reads the equipped weapon's attack_damage. DamageEffect converts weapon percentages to damage at resolution. Skills and effects own ScalableParameter resources. Each stores a base, optional AttributeScaling and optional EffectFormula. FormulaTerm holds operations and coefficient scaling while CombatValue reads raw inputs shared with conditions. There are no effect-index parameter paths or central concrete-effect scaling switches. A visited traversal tunes shared nested effects once.

## Action execution and targeting

BattleSimulation advances at BattleState.HZ, currently 60 ticks per simulated second. Each tick advances living unit timers and statuses, resolves due actions in stable roster order, then asks free living units for an action. Completion wins an interruption timing tie. A unit can start one action per tick.

PriorityAI scans equipped rules in priority order, skipping manual-only entries, and considers the basic attack last. Conditions filter candidates; ordered rankings apply focus and health preferences. Equal rankings preserve formation order. Front-only protection is an explicit FrontCondition preset.

TargetSelector owns anchor legality, default/manual anchor selection, recipient collection, and preview labels. SINGLE, SELF, REAR and ALL are current implementations. Rear membership uses original slots even after the front falls. Capture living group recipients in formation order at acceptance, then skip dead recipients without retargeting.

[ActionRules](../combat/simulation/action_rules.gd) returns an ActionEligibility. The command bar uses `command()` to find a legal anchor while allowing queued orders during a cast. AI, manual orders, inspection and start use `check()` for full eligibility. Both paths use `preview()` for costs, tags and timing. A group cleanse requires at least one eligible recipient. Effects skip individual recipients that fail their requirements at impact. It checks ownership-independent timing/readiness, requirements, legal target, effect eligibility and costs without mutating state. Queueing ignores waits managed by the simulator. Pending commands are per combatant; they replace valid previous orders without paying. When a unit becomes available, try its pending command before AI and revalidate. Invalidated orders emit a dropped event and release the AI on that tick.

Starting rechecks roster and equipped-slot ownership, pays once, and captures activation time from current derived stats. Weapon duration uses the equipped weapon and attack speed; cast duration uses cast speed. Positive durations round up to whole ticks. Instant actions resolve immediately. Effects run in order while each recipient lives.

A completed damaging Attack or basic attack earns one adrenaline per action regardless of timing. Successful completion starts its slot cooldown and user aftercast. Timed actions wait for all aftercast delays; eligible instant skills can overlap them. An interruption retains costs, starts cooldown, and skips effects, adrenaline, completion reactions and aftercast. If every locked recipient has died, the action cancels.

### One activation, many outcomes

BattleSimulation assigns an increasing activation ID on acceptance. ActiveAction records the originating binding, anchor, locked recipients, effective costs and modifier snapshot. HitResult belongs to one hit. ActionResult accumulates direct HP loss and healing for the complete activation and for each recipient. Follow-up reactions have separate contexts and neutral modifiers. They keep attribution and the shared reaction dispatcher. The slot stays reserved through completion hooks, allowing an unrelated instant skill to coexist with a timed cast.

BattleContext exposes a battle-local unit lookup and ordered living IDs. Take a snapshot of a group before applying effects and check survival on each visit. TargetSelector owns the locked membership for ordinary actions.

## Effects, statuses and reactions

SkillEffect is the execution/description/validation/scaling extension contract. Modules mutate state through EffectContext. HitEffect accepts a SkillEffect that declares `produces_hit()` and returns its own HitResult from `resolve_hit()`. It passes that result to linked on-hit children and to caster recovery on positive damage. HitResult distinguishes a landed hit from a prevented hit, so the latter cannot apply linked poison or caster healing. Flat absorption can reduce damage to zero while the hit still lands. A chance block prevents the hit and all linked consequences.

StatusDefinition describes category, stacking/refresh, duration, behaviors, priority, presentation and typed stat modifiers. StatusInstance stores source, potency, remaining ticks and application sequence. Mark, Guard, Aegis and Poison use this same lifecycle. The previous flag/Guard/Aegis/poison-only stores are gone.

Each CombatantState owns a resolver in `combat/simulation/stat_resolver.gd`. It reads the configured unit, equipment and live status list. Change that list through CombatantState so its cache, resource limits and command bar previews stay synchronized. Build previews create a separate resolver without combat statuses. Damage previews call the same effect calculations as combat and show values before target mitigation.

Cooldown work is measured in simulation ticks. SkillSlotState keeps fractional progress in `work_remaining` across encounters. The command bar projects that work through scheduled status expirations without changing the live cache.

For a stat audit, call `unit.stats.breakdown(CombatStat.Type.ARMOR)`. The returned snapshot contains the base, individual source IDs and operations, flat total, additive increase, multiplier, winning override index (−1 when absent), value before limits and final value. Only explicit audits collect this detail.

### Effect resolution

Skills call [EffectContext](../combat/simulation/effect_context.gd). Linked effects and reaction payloads get separate contexts and share their parent's dispatcher. Stateless resolvers borrow the current context for one synchronous call.

| Component | Responsibility |
| --- | --- |
| [CombatEventContext](../combat/simulation/combat_event_context.gd) | Stores participants and action data, resolves event roles and records event attribution. An absent caster stays unavailable to actor-dependent rules. |
| [StatusResolver](../combat/simulation/status_resolver.gd) | Applies, consumes, retimes and cleanses statuses through CombatantState. Checks the instance and version after nested reactions before emitting follow-up hooks. |
| [HealthResolver](../combat/simulation/health_resolver.gd) | Commits healing, hit damage, indirect damage and periodic damage. Preserves the original transition for threshold, kill and defeat processing. |

Direct hits use [HitResolver](../combat/simulation/hit_resolver.gd) for block, mitigation and armor. Attempt reactions see the base and conditional bonus before the block roll. HealthResolver caps health loss, records the hit and flushes deferred removal reactions before resolved-hit callbacks. For a landed hit, raw damage equals blocked damage plus armor prevention, health lost and overkill. A prevented hit skips on-hit children.

Aegis mitigation precedes Guard, which is consumed on the next damaging direct hit. Periodic damage bypasses that mitigation as before. Poison stacks tick independently and cleanse removes the newest eligible stacks. Death clears effects. Battle end clears actions and pending orders. BattleState transfers independent status instances across fights, preserving elapsed ticks, remaining duration and application order. Checkpoints use catalog IDs and stable hero IDs. Effects from departed enemies have no actor in the new fight. Restoring a status updates stats without firing application hooks. Modifiers are derived from active instances, so expiry/removal cannot leave a stale contribution.

[ReactionDispatcher](../combat/simulation/reaction_dispatcher.gd) captures listeners for both participants before the first callback of each phase. Removal and refresh invalidate pending listeners. Status priority and application order precede equipped passive rules and registered callbacks. A synchronous chain skips its active ancestors. The initial event can reach all eligible listeners. At depth 32 or after 4,096 nested callbacks, the dispatcher blocks new nested events and lets already captured listeners finish. Each new top-level event starts a fresh budget.

Action completion runs once after all recipients and before cooldown/aftercast completion. Buff application returns whether an application succeeded or refreshed. Stance exclusivity is enforced when CombatantState applies a status.

### Status indexes and invalidation

[CombatantState](../combat/simulation/combatant_state.gd) updates the canonical application order and a private [status index](../combat/simulation/status_index.gd) before notifying listeners. Indexes live only for the current encounter. Restore rebuilds them from instances in saved order. Rotation removes the old entry, assigns a new sequence number and appends the refreshed instance. The version check invalidates stale listeners while the instance remains live.

- Use `count`, `contains` and `first` for direct lookups. Use `matching` or `in_category` to work with a copy. Hit snapshots copy counts. Shortest and longest timer queries scan only the matching bucket because timers change every tick.
- Ordered iteration and hook candidate lists return read-only snapshots. A mutation discards cached snapshots without changing an outer iteration. Hook buckets store instances. Dispatch reads their current rules and captures the version before callbacks. Custom behaviors still run their live subscription check. Prepared definitions are treated as immutable.
- Self-only end rules are captured directly from the departing instance. They do not subscribe to sibling removals. A separate observing rule on the same instance still subscribes normally.
- Stat changes evict keys from both the old and new modifier sets. Presentation revisions advance even for a status without modifiers. Resource caps update before callbacks. Full restore and cleanup invalidate every key.
- `StatusApplicationResult.outcome` distinguishes rejection, creation, refresh, merge and rotation. Merges preserve source metadata and update the existing timer. The event actor remains the incoming caster. Save validation checks merge caps, extension ticks and order.

See the [stacking guide](CONTENT_AUTHORING.md#choosing-a-stacking-policy) for authoring rules and the [combat benchmark report](COMBAT_BENCHMARK.md) for measurements and limits. Run `godot --headless --path . --script tools/combat_benchmark.gd -- --verify` to compare the eight event and state signatures.

### Empowerment and reaction state

[EmpowermentDefinition](../combat/definitions/empowerment_definition.gd) specializes StatusDefinition with a distinct category and refresh stacking. [EmpowermentRuntime](../combat/simulation/empowerment_runtime.gd) matches scope and tags, previews all matching bonuses, then spends one use of each matched version after payment. A grant refreshed by another callback cannot lose a use to an older snapshot. A cast keeps its captured modifiers through expiry. Triggered effects and periodic ticks run independently of the next-action bonuses.

ActionExecutionModifiers applies flat adjustments, summed increases and multiplied factors in that order. General output precedes the relevant magnitude modifier. Energy and adrenaline are rounded to nonnegative integer costs. Activation speed changes duration before conversion to ticks. Armor penetration is a fraction clamped to 0–1 at impact.

Status snapshots include source binding and trigger counters keyed by stable rule keys. Empowerments also persist remaining uses and numeric modifier values. Register production grants in the catalog's statuses. Restore accepts legacy snapshots without the new fields, clears battle-local activation IDs and recreates independent runtime state without dispatching triggers. Passive counters belong to the equipped battle instance. Status counters travel with the stack.

Runtime applications and checkpoint validation share `StatusDefinition.requires_timer()`. A positive default duration requires a positive timer, even when a skill overrides its length. Authored untimed statuses such as Mark and Guard can still persist without a countdown. Stances, stuns, duration extensions and duration-capped merges always require timers.

## Presentation and historical events

BattleEvent captures IDs, display text and resolved values. Views consume new entries once in order. Their cursor never controls combat reactions. BattleMetrics folds the same results before log filtering, attributing mitigation through the event's captured mitigation entries.

[SkillVisual](../combat/view/skill_visual.gd) composes reusable cast, projectile, contact and persistent phases. The motif label is searchable metadata. Explicit audio families and cast flags drive combat sound. ActorProfile supplies the silhouette and anchors. WeaponDefinition supplies equipment rendering data. A basic attack can use its equipment or a unit override. The originating skill retains its linked cues, so Replenishing Strike can use a weapon contact followed by a healing effect on its caster.

The [impact phases](../content/vfx/impact/) layer a primary shape with optional particles, light and ground effects. The [weapon](../combat/view/vfx/weapon_impact.gd), [spell](../combat/view/vfx/spell_impact.gd), [guard](../combat/view/vfx/guard_impact.gd) and [restoration](../combat/view/vfx/restoration_impact.gd) components share [drawing helpers](../combat/view/vfx/impact_shape.gd). Their shape enums are stored as integers in resources, so append new entries to preserve existing assignments. Keep the main silhouette visible when the particle budget is zero. The rendered battle tests compare frames with a neutral tint and particles disabled.

Life Flask uses one [application splash](../content/vfx/impact/life_flask.tres) and a [smaller glint](../content/vfx/impact/flask_tick.tres) on each heal from the status. Life Drain and Replenishing Strike each use a separate caster cue for recovery. The VFX Lab's Combat simulation mode exercises these events and weapon overrides.

[VisualEffectDispatcher](../combat/view/vfx/visual_effect_dispatcher.gd) indexes slots, passives, status definitions and carried stacks at bind time. Detached event data identifies the emitter, activation, binding, application generation, reaction owner and original target. A rejected application has no success feedback and stays out of metrics. A cue can explicitly request rejection feedback. Fallbacks combine an interrupt and hit on the same activation and recipient, and periodic hits of the same status on a recipient in the same tick. Numbers, history and damage remain independent.

[BattleEffects](../combat/view/battle_effects.gd) samples live actions and statuses on the simulation clock. It keeps timed contact snapshots for resolved events, including delayed components during the end-of-battle tail. The consumed grant's overlay is attached by activation ID, then held by each direct contact until it ends. A cast disappears on interruption. A status aura follows its owner only while the instance lives. Rebinding clears event scopes, overlays and pending contacts. Paused refreshes reuse the prepared frame. Walking and the Arena Viewer can advance scenery separately.

[VisualEffectRuntime](../combat/view/vfx/visual_effect_runtime.gd) owns the per-view pools and light selection. [EffectCanvas](../combat/view/effect_canvas.gd) draws shared primitives on ambient, ground, near-scenery, projectile and burst layers. Each ribbon uses one indexed triangle submission. The [budget](../content/vfx/budget.tres) controls detail independently of combat. Saturation keeps target warnings and lightweight contact and flight markers. See [VFX measurements](VFX_PERFORMANCE.md).

Tooltips ask modules for descriptions, glossary and scaling text. Pinned inspection cards retain a value snapshot and a copied visual profile, not a live hero reference. ScoutingParameter refers to a stable effect key and typed parameter. It evaluates the same enemy scaling operation on a private copy.

BattleView manages cards, log scrolling, telegraphs, selection, results and scenery. Scenery offsets affect presentation/hit testing while combat targeting uses original slots. Events and visual caches use stable IDs; metrics comparisons use encounter IDs.

The [shared arena](../combat/view/arena.gd) owns the camera, formation projection, ground plane and spell lights. Battle selects a presentation resource using the one-based fight number. The mounted scene stays in place across matching fights. Switching levels replaces its geometry and ambient settings before the walk begins. The saved completed count determines the destination on resume. See [arena authoring](CONTENT_AUTHORING.md#arenas).

## Mode integration

[BattleSession](../app/battle_session.gd) supplies an ordered route, initial stage, header and supported controls. The default session runs practice battles. A mode can override `current` to refresh a fight, `prepare` to apply resources and `finish` to resolve an outcome. Returning true advances within the shared battle screen. Returning false stops playback so the controller can present its own next action. The simulation receives a normal EncounterDefinition throughout.

[Adventure](../app/adventure_session.gd) checkpoints each result and supplies a camp intermission. [Expedition](../app/expedition_session.gd) keeps the sequence in one session and reports defeat or the final victory to the controller. [Story](../app/story/session.gd) runs one fight per session so each win can commit rewards and the next fight together.

### Story

[Story progression](../story/progression.gd) supplies cumulative XP thresholds for recruitment, builds, trainer requirements and victory animations. Trainer tiers gate the initial party purchase. Equipment still checks profession and weapon eligibility. Campaign upgrades version 1 saves in memory, preserving each hero's level and converting progress within that level to the new scale, rounded down to whole XP. The next save writes version 2.

Choose **Story mode** from the main menu. [Campaign](../story/campaign.gd) owns a separate versioned `.story` file and backup. It keeps stable character IDs, ordered deployment, personal XP, attribute ranks and skill bars, shared learned skills, gold, quest claims and completed encounters. Party and combat use the same profession build and point budget. Existing heroes without saved ranks start with the full budget available. The encounter builder uses PartySetup.combatant and creates distinct bindings for each equipped skill.

Greenvale defines ordered routes. Deployment accepts only the first stage of a route. The Sunken Vault has its own entrance. Checkpoints retain the current mission and wave, while the battle HUD and victory screen count fights across the route. Old checkpoints default to the main mission. The [victory screen](../app/story/victory.gd) reads the completed reward summary from the campaign, so skipping or replaying presentation cannot grant rewards.

[Greenvale](../content/story/greenvale.gd) defines locations, enemies, levels, mission limits, recruits and rewards. Set a mission limit to override the regional default. The [controller](../app/story/controller.gd) hosts the village, map, deployment, party and trainer screens. Committing a fight saves the generated enemies and attempt number. On resume, the same attempt starts from its original resources. Only the current attempt can grant rewards. Failed writes block advancement until retry.

## Adventure and persistence

Main supplies an Adventure session to Battle. Adventure owns the starting setup, current builds, completed count, XP, camps and carried resources. Routes fix enemy levels at departure. Each finished stage is accepted once. Ordinary victories preserve HP, energy, adrenaline and cooldowns by instance/binding identity. Level gains preserve missing HP on living heroes. Fallen heroes stay down until camp.

Camp restores resources through fresh combat-state initialization. Party effects follow the saved status lifecycle. Enemy state is local to each fight. Recap/travel do not advance combat timers. BattleSimulation.advance returns unused time so a slow frame can cross result/travel phases without losing time. Pause/menu suspension stop those clocks. Defeat/final victory close the route; restart uses its initial snapshot.

Party setup uses schema version 3. Each profession selection stores a primary ID independently of the original hero key. Version 2 parties derive primaries from their original hero definitions and gain the new reserve skills. Run envelopes remain version 2 and accept either nested party version. Restore rejects any change of primary between departure and checkpoint. The default path is user://practice_party_v2.json and its .run companion. Version 1 is unsupported, and old files remain outside the new loading/writing paths. Restore validates candidates before replacing live state. SaveStore writes a temporary file, verifies it, backs up a valid previous file and renames. Menu tests use isolated paths.

### Combat checkpoint validation

Adventure and Story reconstruct the party and its saved statuses in a temporary battle before checking resource caps and each hero’s skill bindings. Expedition allows skills to move between heroes and keeps timers for reserve copies. It validates those timers against the owned copies and basic attacks against hero IDs. An invalid checkpoint fails before replacing live state.

All three modes store remaining cooldown work in ticks, including fractional recharge. A build change preserves the current timer. The next use calculates a fresh duration at action end. Reject negative, nonfinite and unsafe numeric values. Enforce fixed durations and explicit formula maxima. Saves do not store historical ranks, so the current tuned duration cannot bound a scaled timer. Uncapped formulas have the same limitation.

Status checks cover stack limits, identity, sources, durations, extensions, rank snapshots, reaction counters and empowerment uses. A stun or stance must have positive duration. Restoring the snapshot runs no application or removal reactions.

## Inspection controls

Party setup and battle each own an Inspect CanvasLayer. Add it after other controls so Esc dismisses inspection cards before game commands. Bind controls with Inspect.hint or Inspect.bind; keep one current binding per control. The overlay supports hover/focus previews, Alt locking, pinned comparisons, dragging and adjacent weapon rows.

Keep the overlay during ordinary battle transitions and rebuilt controls. Reset it when changing screens inside one host. Hiding a suspended screen clears its cards. Suppress transient previews during skill transfers.

## Expedition

[Main](../app/main.gd) owns independent Adventure and Expedition screens. The [Expedition controller](../app/expedition_controller.gd) manages setup, atlas, roster, reward and recap views. Combat nodes supply an encounter route and a single arena to the battle scene. Between fights, the battle scene uses the shared recap and walk transition and carries the party’s resources forward with Expedition’s health floor.

**World.** [World](../expedition/world.gd) generates four staggered bands around the central stronghold. A reserved inward path provides a recruitment opportunity within three stops. Guardians occupy other routes. The sanctuary has ID 0 and the final boss ID equals the selected map size. A breadth check over completed locations determines previews, silhouettes and hidden sites. Only the boss is reachable at full Threat.

**Rendering.** [Terrain](../expedition/terrain.gd) builds a batched mesh in an isolated 3D viewport. Height and radial samples drive local corruption. [Atlas](../expedition/atlas.gd) projects the paths and markers. Scroll to zoom, drag with the right mouse button to pan and use Recenter to reset. Select a reachable marker or use Open Routes, then confirm in the preview.

**Party.** [Party](../expedition/party.gd) keeps every recruited hero in the skill ownership model. Its separate active list selects the combatants to deploy. Carry health, energy and adrenaline by hero ID and timers by copy ID. Use the Party screen to allocate attributes, assign secondary professions and weapons, transfer skills and edit priorities. Camps restore resources and allow swaps.

**Persistence.** [Run](../expedition/run.gd) stores a versioned envelope at the configured party save path plus `.expedition`. It includes profile unlocks, seed, generated layout, progression, roster, committed node and pending options. A relaunch validates the layout and rebuilds the encounter from the same versioned rules and seed. Increment the generator version when changing seed semantics. An incompatible save must be preserved. The backup mirrors the committed state so a terminal outcome cannot be undone by restoring an old encounter.

**Resolution.** Save before combat. A live menu suspension preserves the current fight. Relaunching starts at the first fight of the committed route. The run, location and fight identify the encounter. Loading checks each enemy formation, scouting values, arena, corruption and reward roll. Saves that committed only a finale derive their approach fights from the same seed. Each save must survive a JSON round trip before replacing either checkpoint. Failed writes block progress until retry. The final victory awards XP, increments Threat and persists the pending choice. A defeat in any fight ends the run. Terminal saves retain the recap and earned profile entries and discard the temporary party. Adventure and Expedition share Codex knowledge. Expedition records its own discoveries.

## Verification

Run from the project root with Godot 4.8's console executable.

~~~powershell
$godot = 'C:/projetos/godot/Godot_v4.8-stable_win64.exe/Godot_v4.8-stable_win64_console.exe'
& $godot --path . --headless --editor --import --quit
& $godot --path . --headless --script tests/run_tests.gd
& $godot --path . --headless --script tests/run_tests.gd -- --suite=story
& $godot --path . --headless --script tests/story_scene_test.gd
& $godot --path . --headless --script tests/battle_scene_test.gd
& $godot --path . --headless --script tests/menu_test.gd
& $godot --path . --headless --script tests/inspection_test.gd
& $godot --path . --headless --script tests/battle_effects_test.gd
& $godot --path . --headless --script tests/arena_test.gd
& $godot --path . --headless --script tests/extensibility_scene_test.gd
& $godot --path . --headless --script tests/expedition_menu_test.gd
& $godot --path . --headless --script tests/atlas_scene_test.gd
& $godot --path . --headless --script tests/run_tests.gd -- --suite=expedition
& $godot --path . --headless --script tools/expedition_balance.gd
~~~

The Expedition suite covers all size, difficulty and modifier combinations and checks route guarantees, rewards, restore and party state. The menu scene test uses an isolated save. The atlas test covers fog, bridges, keyboard navigation and pointer input. For screenshots omit `--headless` and append `-- --capture` to the menu test. The balance script compares direct, exploratory and guardian-seeking policies on three fixed seeds with each starting profession. Its timer covers simulated combat only. Measure decision time separately during playtests.

For action and reaction regressions, use `-- --suite=combat_architecture` and `-- --suite=reaction_chain`. Run `tests/battle_sandbox_test.gd` for both playable examples and `tests/vfx_lab_test.gd` for both catalog preview paths. Run `tests/visual_runtime_test.gd` for profile validation, dispatch, lifecycle, pooling, saturation and Lab controls. Run `tests/battle_effects_test.gd` with rendering enabled for the lighting checks.

Use -- --suite=extensibility for focused extension checks. An unknown suite or zero checks fails. Append -- --fail-check to verify the runner's nonzero failure path.

The simulation suite compares event histories and final state at 24 and 144 FPS. Adventure checks exercise 80 boundaries, save/resource carry and automatic combat from levels 1, 10 and 20. Scene checks cover pause, speed, restart, targeting, feedback, menus, transfers, new-schema restore, backup recovery, inspection and VFX.

The extension suite adds a data-authored enemy, weapon, skill and status in an injected catalog; checks rename-safe identities, repeated copies, scaling isolation, reactions, hit consequences and validation failures; and runs a new effect module without editing dispatchers. Its scene suite renders that content and exercises an eight-slot policy without enabling a new run-editor feature.

For visible captures, omit --headless and append -- --capture to the scene scripts. Inspect .godot/extension-proof.png and .godot/extension-eight-slots.png. Finally Play the normal game: test Mark/Execute, interruptions, Aegis/Guard, independent Poison/Purify, equipment previews, pause/restart, camp and resume. Watch for stale indicators, repeated events and Godot script errors.
