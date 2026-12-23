# Code architecture

Open this project in Godot 4.8 and press **F5**. Choose **Configure party** to edit the practice roster or **Quick start** to start an 80-fight adventure with the saved formation. Esc opens the menu during combat. Resume keeps the current battle in memory or loads the last completed encounter boundary after reopening. Editing the starting defaults leaves the active adventure intact. Space pauses or resumes, R restarts the route, and the speed button switches between 1× and 2×. Scroll over the battle log to review earlier actions.

Use [Game design](GAME_DESIGN.md) for gameplay decisions. Use this guide when adding content, changing combat code or reviewing a pull request. The sample values in `content/` exist to demonstrate the rules.

## Where a change belongs

| Path | Responsibility | Examples |
| --- | --- | --- |
| [app/](../app/) | Own the running battle and connect the scene to it | Entry scene, pause, speed, restart |
| [party/](../party/) | Own practice setup, equipment rules and the party editor | Formation, skill library, transfers and priority order |
| [combat/definitions/](../combat/definitions/) | Define typed Resource fields and queries | Skill timing, combatant stats, encounter slots |
| [combat/effects/](../combat/effects/) | Resolve individual outcomes using a short-lived context | Damage, status application, interruption |
| [combat/ai/](../combat/ai/) | Propose eligible actions using the equipped order and authored preferences | Avoid an existing Mark, interrupt a cast |
| [combat/simulation/](../combat/simulation/) | Enforce the rules and own mutable state | Payment, activation, cooldown, events |
| [combat/view/](../combat/view/) | Render existing state and events | Health bars, log, pixel characters, scenery |
| [content/](../content/) | Store editable game data in local `.tres` files | Skills, units, encounters |
| [assets/](../assets/) | Store imported media | `characters/`, `environments/`, `ui/icons/`, `ui/fonts/`, `vfx/`, `audio/music/`, `audio/sfx/` |
| [tests/](../tests/) | Exercise the same combat code and scenes that ship | Headless checks, test Resources, Play smoke test |

Keep scenes and their scripts together. Use snake_case for files, variables and methods, PascalCase for classes and nodes, and UPPER_SNAKE_CASE for constants. Use typed GDScript and typed exported Resources. Keep stable skill IDs separate from display names. Commit Godot-generated script UID files with their scripts.

## Ownership and dependencies

```text
Main → MainMenu / PartyEditor → PartySetup.snapshot()
Battle
  ├─ creates BattleSimulation(encounter, policy)
  │    ├─ BattleState → CombatantState → UnitSkillLoadout → SkillSlotState
  │    ├─ PriorityAI.choose → ActionRules.allowed
  │    └─ ActiveAction → SkillEffect.resolve → EffectContext → BattleEvent
  └─ binds BattleView to current state and forwards new events
```

**Authored data is shared.** Treat definitions, rules and effects as read-only for the lifetime of a fight. Two units can use one skill Resource. Each equipped slot gets its own cooldown. Future run inventory should give each acquired copy a separate identity and bind it to a slot between fights. Keep the shared skill ID as the reference to its definition.

**Route lifetime.** Main injects an [Adventure](../party/adventure.gd) into Battle. This RefCounted object owns the starting snapshot, current party, XP, completed count, camp flag and carried resources. PartySetup.route cycles from the chosen opener and fixes enemy levels at departure. The [progression Resource](../content/progression.tres) holds the reference tables. Its [script](../party/progression.gd) defines editable gains, route length, scaling factors and schedule rules. No autoloads are needed. Running battle.tscn alone still permits a single encounter for isolated tests. Battle coordinates the fight, victory recap and walk using scaled frame time. BattleSimulation.advance returns any time left after the terminal tick so a slow frame can cross phases without losing time. Defeat and the final victory stop the route. Pause and menu suspension also stop the transition clock.

Each stage binds a fresh BattleState at tick zero. Adventure.resolve accepts each finished stage once. It awards XP, derives the new level, preserves missing HP and records energy, adrenaline and cooldown ticks by hero title and skill ID. Adventure.current rebuilds party definitions from base values. Adventure.apply_resources restores the pools before the view binds. Camp deliberately leaves the carry dictionary empty so normal initialization restores all heroes. BattleState.carry_party_from handles standalone practice tests that share immutable definitions. Each encounter owns its mutable state. Temporary effects, actions, orders and enemy state stay local to each fight. Recap and travel do not advance resource timers. Restart skips the handoff. The view animates scenery layers and actor offsets while the next fight waits. These offsets only affect presentation and pointer hit testing. Formation and targeting use the original slots. Orders issued during travel are held for the next combat tick. Per-encounter metrics exclude recap and travel. The [waystation](../combat/view/waystation.gd) renders a 3D quay and distant shore into a cached SubViewport. Travel scrolls the two spans at different rates. Camera3D projects each preset ground point into BattleView coordinates. Keep cards in roster order and draw actors from far to near. Pointer selection checks the nearest first.

**A battle owns its state.** The simulation and timers are `RefCounted` objects. Active actions hold a primary target index and the locked recipient indices within the battle’s stable roster. Defeated units stay in their slots. Each context lives for one resolution. Never store one on a Resource. Restart constructs a new battle and rebinds the view, including its log cursor. The speed control only scales elapsed time.

**Scenes provide dependencies.** [Main](../app/main.gd) owns navigation, the editable [party setup](../party/party_setup.gd) and persistence. The practice save in `user://practice_party_v1.json` holds the selected encounter path, opening focus slot, formation, skill IDs in priority order, manual reservations and starting speed. Reject invalid or duplicate assignments before replacing the current setup. The save also includes starting level, weapons and per-attribute ranks. Legacy profession ranks are validated and refunded. Lowering the starting level refunds an over-budget hero’s allocation.

**Checkpoints.** [SaveStore](../app/save_store.gd) writes full-precision JSON to a temporary file, verifies it, backs up the previous file and renames the temporary file. The separate `user://practice_party_v1.json.run` stores version 1, initial and current configurations, completed count, XP, pending camp and resources. Resume validates the XP schedule, roster and resource bounds. The loader tries the backup on invalid data and ignores temporary files. A terminal marker prevents resuming a completed adventure. In-memory suspension also retains outstanding actions.

After victory 76, a level-one start has 140,600 XP. The checkpoint opens [camp](../app/camp.gd) with 200 points per hero. Confirming writes another checkpoint for fight 77 with the updated ranks. Reopening either checkpoint never replays the reward.

[Battle](../app/battle.gd) takes a snapshot of the configured encounter and supplies a policy. A test can supply a different policy, as the passive test double does in [run_tests.gd](../tests/run_tests.gd). Keep AI preferences separate from legal activation rules. Manual commands use the same validation and payment path and bypass AI preferences.

**Professions.** [ProfessionDefinition](../combat/definitions/profession_definition.gd) Resources describe the six professions, weapons and practice attributes. A hero’s primary comes from the authored combatant. PartySetup owns a mutable [ProfessionBuild](../party/profession_build.gd) per hero. Its optional secondary and rank allocation are stored under professions in the practice save. Missing data loads as no secondary and zero ranks. Restore validates candidate builds, budgets, dependencies and reservations before replacing live state.

ProfessionBuild.weapon_source references either the primary or secondary ProfessionDefinition. Its weapon name is saved alongside the ranks. Older saves use the primary by default. ProfessionBuild.configure copies the equipped weapon and its attack time into a combatant for both the editor preview and the route. Use PartySetup.set_weapon to switch equipment and release incompatible skills. SkillDefinition.requirement checks the required profession against both slots and compares the required weapon with the equipped type. Keep weapon and profession requirements on skill Resources. Use PartySetup.set_secondary to refund outgoing ranks and release skills through unequip. The editor preview and snapshot both call ProfessionBuild.tuned. SkillDefinition.scaling maps an effect index and field such as `0.amount` or a timing property such as `cast_time` to attribute weights. The build edits a private skill copy. Keep attribute names stable for saves. When reordering effects, update scaling indexes. The camp and setup panels share [attribute controls](../party/attribute_rows.gd). Combat still owns separate slot timers. Profession titles currently act as stable keys, so migrate saves before changing them.

### Floating tooltips

[Inspect](../app/inspect.gd) adapts [the RPG inspector](../../skill-node-roguelike-rpg/campaign/inspect.gd). Party setup and battle each own one CanvasLayer. Call `add_child(tips)` in the screen’s ready method. Add it after the other controls so Esc closes the top card before game commands run. Use one of these bindings whenever a control is built or its meaning changes.

```gdscript
const Inspect = preload("res://app/inspect.gd")
var tips := Inspect.new()

func bind_control(control: Button) -> void:
    Inspect.hint(control, "Move up", "Raise this skill’s priority.")

func bind_skill(control: Button, hero: CombatantState, rule: SkillRule) -> void:
    var owner := "Equipped by " + hero.definition.title
    Inspect.bind(control, Inspect.Content.describe(rule.skill, hero.definition, rule, rule.manual_only, owner))
```

Keep one tooltip binding per control. The overlay handles pointer hover and keyboard focus. A 160 ms hover opens a card, a 130 ms handoff prevents flicker between controls, and a 220 ms grace period lets the pointer cross the gap. Use the optional `side` flag for lists that need adjacent rows to stay clickable. The [weapon picker](../party/weapon_picker.gd) provides an in-screen button for each option.

[Tooltip content](../app/tooltip_content.gd) receives a tuned skill from the setup build or the combatant’s equipped rule. Bind only display values. The inspector refreshes a changed preview even when the pointer stays still. A pinned card keeps a snapshot without retaining hero state. Adding a new effect requires updating the summary and any relevant glossary text. Use the actual effect values for durations and amounts.

Keep the overlay through ordinary battle transitions and rebuilt party controls. Call `tips.reset()` before opening a different screen inside the same host. Hiding a suspended screen also clears its cards. Suppress temporary previews during skill transfers. Floating combat numbers remain in the battle view.

**Manual orders.** PartySetup tracks reserved skill IDs while the practice pool has one copy per skill. Snapshot duplicates each SkillRule before setting manual_only. PriorityAI skips these rules and retains the basic attack. The command bar only stores the current selection and aim. The battle controller routes input to BattleSimulation.queue_skill and cancel_pending. Each CombatantState owns one pending slot and target ID. Never store a pending order on a shared skill.

ActionRules.rejection adapts the pure eligibility query from the RPG’s ActionRuntime. Submission checks the equipped slot, cooldown, target and costs without spending. A valid request replaces the previous order. On the next available tick, try the pending order before the AI. A timed order holds the unit through aftercast. An instant order can start during aftercast. Explicit targets stay fixed. Group actions collect living recipients at activation. Recheck eligibility, start through BattleSimulation.start and record manual starts in the log. If revalidation fails, emit a dropped event with the reason and allow the AI to choose on that tick. Defeat, battle end and restart discard pending orders.

**The presentation reads results.** The simulation has no dependency on a scene tree, node path, animation, camera, UI or global event bus. The view may read live state. It must never modify it or decide damage. Each [BattleEvent](../combat/simulation/battle_event.gd) stores values captured when the event occurred. The view consumes new entries once, in order. Avoid storing live model references in historical records.

**Combat metrics.** [BattleMetrics](../combat/simulation/battle_metrics.gd) accumulates resolved events as BattleView advances its cursor, before log filtering. Bind creates a fresh accumulator. Hit events capture the Aegis source and the amount blocked by self-only Guard, so the view never reconstructs mitigation from current buffs. [PerformancePanel](../combat/view/performance_panel.gd) computes fight-wide rates from BattleState.tick and HZ. Main shares the last completed summary per practice encounter title across battle scenes. This comparison lasts for the session. Use stable IDs if encounter titles become localized or nonunique.

**Use no autoloads by default.** Compose dependencies at the nearest common parent. Only consider an autoload if a service must survive independently of all scene roots. Document its lifetime, reset behavior and test replacement before introducing one. A global script class name registers a type and creates no shared instance.

## How a skill resolves

1. [BattleSimulation](../combat/simulation/battle_simulation.gd) advances at 60 ticks per simulated second. It updates living units, expires protection and ticks individual Poison stacks, resolves due actions in roster order, then asks for new actions. A unit can start one action per tick. Instant actions resolve immediately when accepted.
2. [PriorityAI](../combat/ai/priority_ai.gd) scans the automatic rules in order, followed by the basic attack. It returns a slot and target together. Attacks prefer a valid party focus, then the first eligible living opponent. Each candidate must satisfy the rule, so an interrupt can skip an idle escort. Ally skills select the first living ally unless the rule ranks eligible allies by health fraction. Equal fractions preserve formation order. The health threshold is an AI preference. [ActionRules](../combat/simulation/action_rules.gd) checks readiness, timing, target side, each effect’s `can_target` condition, aftercast and affordability without changing state.
3. Starting an action rechecks eligibility and ownership, spends the full cost once and captures its timing. A weapon action uses weapon time divided by the product of attack speed and the skill speed multiplier. Cast time uses cast speed. Positive durations round up to whole ticks.
4. At resolution, run the effects in order while the target lives. A damaging weapon action earns one adrenaline for the entire action. Successful completion starts the slot cooldown and any user aftercast. Instant actions can overlap independent aftercast delays. Timed actions wait for all of them.
5. An interrupt must land before the target’s due tick. Cancelling a wind-up starts the cooldown and retains costs. It skips effects, rewards and aftercast. An action cancels if all locked recipients have died by resolution. Completion wins a timing tie. Stop when a side falls.

### Follow Execute through the code

[Execute](../content/skills/execute.tres) costs one adrenaline. The Warrior first uses a basic attack to earn it. Mark can appear or disappear during the wind-up. [DamageEffect](../combat/effects/damage_effect.gd) checks at resolution and calls [EffectContext.hit](../combat/simulation/effect_context.gd) once. A marked hit combines 26 base damage and 30 bonus damage. The context removes Mark, clamps the actual health loss and records one hit. The next unmarked Execute deals 26 before clamping.

| Relationship | Configure | Expected behavior |
| --- | --- | --- |
| `produces` | `ApplyStatusEffect.status = Mark` | One Mark on that target |
| `exploits` | Set a bonus status and amount, leave `consume` off | Bonus while present, preserves the status |
| `consumes` | Set the same bonus fields and enable `consume` | Bonus once, removes the status |

Use `SkillDefinition.relationships()` for descriptions. Derive labels from the actual effects. The reference RPG’s `consumes` tag can also describe a non-removing interaction. Check behavior before translating tags.

## Extend the example

### Compose a skill in the Inspector

1. Create a `SkillDefinition` in `content/skills/`. Give it a unique ID and title, select Weapon, and set its speed multiplier above zero.
2. Add a new `DamageEffect` with amount 12 followed by a new `ApplyStatusEffect` with status `Mark`. Save. Compare with [marked_shot.tres](../tests/fixtures/marked_shot.tres). Make nested effects unique before changing settings that should apply only to this skill.
3. In a test copy of a combatant, add a `SkillRule` to `priorities`, assign the skill and drag the rule into order. Keep a free basic attack assigned. Use the test combatant in a copy of the encounter and set the Main node’s encounter field.
4. Check the event order and remaining health. The saved fixture runs in [skill_effect_test.gd](../tests/skill_effect_test.gd).

### Introduce a new mechanic

Extend [SkillEffect](../combat/effects/skill_effect.gd) in its own file. Export only configuration. Implement `resolve(context: EffectContext) -> void`. Add a small context operation if the effect needs a new capability. Implement `relationships()` when the outcome has a status interaction. The simulator dispatches all effects through the same method.

For example, this test effect records a second status only after an earlier effect applies Burning.

```gdscript
class_name BurningProbe
extends SkillEffect

func resolve(context: EffectContext) -> void:
	if context.has_status(&"Burning"):
		context.apply_status(&"Ordered")
```

For production code, add tests for a matching and missing condition. Check that resolving twice leaves the authored effect unchanged. Avoid adding skill ID branches to the simulator or view.

## Reference RPG and scope

The loadout loop adapts [UnitSkillLoadout](../../skill-node-roguelike-rpg/scripts/systems/skill/unit_skill_loadout.gd). The activation and payment rules follow [ActionRuntime](../../skill-node-roguelike-rpg/scripts/systems/action/action_runtime.gd) and [UnitState](../../skill-node-roguelike-rpg/scripts/systems/units/unit_state.gd). The [AI evaluator](../../skill-node-roguelike-rpg/scripts/systems/ai/ai_rule_evaluator.gd) informed pure candidate checks. The reference links assume the projects are siblings. The running game uses only local scripts and Resources.

The [RPG target selector](../../skill-node-roguelike-rpg/scripts/systems/ai/ai_target_selector.gd) informed candidate filtering and stable ordering. Encounter enemy slots can share a Resource. Each slot has its own state and roster ID. Use the ID for focus, events and actions. Numbered display names are presentation only. PartySetup stores an optional enemy slot for opening focus. BattleState converts that slot to a roster ID. BattleSimulation.set_focus accepts a living enemy ID or −1 to clear. Focus changes affect future automatic attacks only. Death clears the live order.

SkillDefinition.Pattern supports SINGLE, SELF, REAR and ALL. Capture living recipients in formation order at acceptance. Rear membership uses original slots even after the front falls. Resolve each surviving recipient with a fresh EffectContext and finish the action once for cost, cooldown, aftercast and adrenaline. Guard is spent on the next damaging direct hit after Aegis. The view draws warnings from the active cast’s recipient list.

The [Cleric](../content/units/cleric.tres) adapts the RPG’s [healing effect](../../skill-node-roguelike-rpg/scripts/systems/skill/effects/heal_effect.gd), [category removal eligibility](../../skill-node-roguelike-rpg/scripts/systems/skill/effects/remove_category_status_effect.gd), [health condition](../../skill-node-roguelike-rpg/scripts/systems/ai/conditions/ai_health_condition.gd) and [timed protection](../../skill-node-roguelike-rpg/scripts/data/skills/protective_enchantment.tres). Effects delegate mutations to EffectContext. CombatantState keeps Mark as a flag, Aegis as a reduction and timer, and Poison as an ordered array of independent stacks. Purify pops the newest stacks. Heal records actual HP restored. Aegis reduces direct hits before HP loss and leaves periodic damage unchanged. Defeat, battle end and restart clear temporary effects.

PartySetup upgrades two-member practice saves by adding the default Cleric in the last rear slot before validating the full roster. The practice view supports three allies and one to three enemies. Extend its layout before adding more participants. Future work includes more ailment types and a full run editor. See [the design milestones](GAME_DESIGN.md#first-playable-in-godot).

## Verification

Run from the project root with Godot 4.8. On Windows use the console executable for reliable exit codes. Set `$godot` to your installed executable if the command resolves to another version.

```powershell
$godot = 'C:/projetos/godot/Godot_v4.8-stable_win64.exe/Godot_v4.8-stable_win64_console.exe'
& $godot --version
& $godot --path . --headless --editor --import --quit
& $godot --path . --headless --script tests/run_tests.gd
& $godot --path . --headless --script tests/battle_scene_test.gd
& $godot --path . --headless --script tests/menu_test.gd
& $godot --path . --headless --script tests/inspection_test.gd
```

The runner exits nonzero on a failed check. Append `-- --fail-check` to the simulation command to verify the failure path. The simulation suite compares complete logs and final health at 24 and 144 FPS. The scene test verifies pause, speed, restart, event delivery, Mark and interrupt feedback. Run it without `--headless` and append `-- --capture` to save screenshots in `.godot/`.

The inspection test covers mouse and keyboard previews, Alt locking, pinned comparisons, dragging, weapon selection, refreshed combat slots, Esc priority and screen changes. Run it with a window and `-- --capture` to inspect the screenshots in `.godot/`.

The menu test checks drag and drop, transfers, search, filtering, save and reload, scene transitions and resume using an isolated test save. It reopens a pending camp, confirms spending, simulates a partial write and recovers a backup.

[Adventure tests](../tests/adventure_test.gd) exercise the 80 boundaries with scripted outcomes, then run automatic combat from levels 1, 10 and 20. These runs use the default formation and priorities and spend available points in attribute order at setup and camp. Compare wins, simulated time, direct damage and healing when changing balance. A complete run demonstrates viability for those builds only.

Finally press Play. Choose Configure party, select Hollow Crossing, restore the defaults and start the battle. Confirm the charged attack is interrupted, the first Execute consumes Mark and the next earns no bonus. Check Aegis blocked damage, Poison stacks, Purify and actual HP restored in the log. Restart during wind-up, during aftercast and after the result. Check for stale indicators, duplicated events and Godot errors.
