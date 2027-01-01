# Skill Workbench

## Using the Skills screen

Open the project in Godot 4.8 and select **Skills** in the main workspace. The [plugin](../addons/skill_workbench/plugin.gd) is enabled in project.godot. If disabled locally, enable **Skill Workbench** in Project Settings → Plugins. Open a skill from the FileSystem or use the library to search by title, ID, type, profession, weapon, effect or related status.

1. **New skill** offers every registered type and an untyped start. **Duplicate** copies the selected skill and its associated AI rule into drafts. Choose a unique lowercase file ID. Save or discard unsaved work before switching. New resources use the existing content/skills, content/ai and content/statuses directories.
2. **Skill** opens the type buttons and activation fields. Selected types are highlighted. Inherited types appear below. Review a change before applying it. The type change keeps existing branches and scaling. Use the relevant branch's palette to add missing effects. A type recipe supplies editable initial numbers, with no balance guarantees.
3. **Execution** shows the ordered graph. Select a branch heading to insert a compatible effect, or a numbered effect to edit, copy, unlink, reorder or remove it. Choosing a new single producer replaces the current one. Use **Scaling** beside a number for attribute weights and formula terms. Press Enter or leave a text field to commit. Enter tags separated by commas.
4. **Status** links to an existing definition. **Fork** gives the application its own status file and leaves other references alone. **Edit** opens the linked file after showing the catalog users. Its changes apply to all users. Review each status section in the outline, including modifiers and reaction payloads. For example, create an Imbuement and select **Reactions → Every third attack → Blind**. Adjust the hit count, scope, filters and duration. Remove the starter armor modifier if you only want the reaction.
5. **AI** exposes manual-only, automatic conditions and ordered target preferences. The screen uses the first matching external collectible or reserve rule, then checks a same-named AI file for the correct skill. Unit-specific variants remain outside this workflow. Check AI choices in the battle sandbox.
6. **Review & save** lists dirty files and uses the [shared document store](WORKBENCH_INFRASTRUCTURE.md). Undo and redo act on the selected file. Resolve problems shown below the forms before saving. The preview is generated from resource descriptions, not a simulation. Save before leaving the editor.

**Review & save** keeps new files unregistered. Use **Register statuses…** for a reviewed status catalog change. Skill availability remains a separate [content authoring](CONTENT_AUTHORING.md) step.

### Previewing attribute scaling

Open **Scaling** beside a skill, reaction or status value. For a fixed status amount, choose **Use scaling** first. Add **Attribute**, then choose at least one entry under **Weights**. The same chart used by the story party build panel appears below the rule. Each curve varies one attribute from zero to the progression cap while holding the others at their preview ranks. Change **Preview rank** to move the gold marker and see how the other curves respond. These ranks are local to the editor and never enter the draft or undo history.

The chart uses the parameter's authored units. Weapon damage shows a percentage because there is no equipped weapon in the editor. Duration can inherit the linked status default. A formula's base and its individual term coefficients have separate curves. Final damage, healing and other combat-dependent outcomes still require a battle context.

### Registering statuses

1. Open a standalone status or the skill using it. **Register statuses…** works both before and after saving. If a registered skill now points to a new status, use this action to save both changes together.
2. Review the proposed additions by title, ID, category, file and usage path. The list includes unregistered statuses reached through linked skills, AI rules, reactions and nested references. Already registered files are omitted. Check the definitions to append, including their **Active** dependencies. No entries are preselected. **Inactive** paths preserve settings for other modes. For example, switching a value from Query to HP keeps the query's status on disk. Registration is optional unless another active path needs that status.
3. Check **Files to write**. **Save & register** saves every dirty linked document, including unchecked drafts, and appends only the checked definitions to `content/catalog.tres`. Clean status files stay untouched. Detached edits remain pending. Cancel leaves the session unchanged.
4. The workbench validates the combined catalog and checks for disk changes. Resolve duplicate IDs, missing dependencies or stale reviews before retrying. Successful registration refreshes the library. It does not add skills, AI rules, starting knowledge or collectibles. Undo edits the selected document and does not remove catalog entries.

### Authoring a standalone status

Switch the library from **Skills** to **Statuses**, or open a status file from Godot's FileSystem. Search by title, ID, category or referencing file. For example, searching for `stance_dancing` finds Dancing Strike through its passive. **Saved references** shows direct file and property paths from saved skills, AI rules, passives and statuses. It includes serialized references even when a condition is inactive. It does not track unsaved edits or predict combat execution.

- Select a **Saved reference** to open its skill, status reaction or AI rule at the matching field. Passive references open the nested resource in Godot's Inspector. Switching files prompts before discarding pending edits.
- **Rename status ID…** checks for conflicts and validates the proposed catalog. It keeps the filename and resource links intact. Check any scripts or external data that use the old ID as text. Undo restores the previous ID.
- Status pickers filter incompatible options for specialized effects while keeping the current selection available for repair. **Clear inactive** removes the listed unused inputs from the current resource in one undoable edit. Switching modes alone preserves those inputs.
- **Review & save** lists changes to status settings, registered consumers and catalog validation results. The consumer list includes indirect links and preserved settings. It describes possible impact, not which effects will fire in battle. Registration shows this check before applying the selected additions, then validates the final selection on save.
- **New status** starts a general status or an empowerment with the Sigil starter bonus. **Duplicate** copies the active document with its internal parameter links intact. Shared assets keep their existing paths.
- On a status picker, **New** creates and attaches a draft to an empty field. **Fork** copies the current definition and changes just that field. **Edit** opens the shared definition in this session. Unsaved statuses remain selectable after unlinking. Review detached changes before saving.
- For dynamic text, enter a **Description Template** such as `Deal {0} damage.` and choose the matching parameter under **+ Bind {0}**. The preview follows its base value. Removing a mechanic can leave a broken binding. Follow the review link to replace it or remove the binding and update the template. Without bindings, use **Description** directly.
- Regeneration divides potency by the definition's duration. Give it a positive duration even when the applying effect supplies an override.
- **Visuals** supports the status profile and the empowered profile where applicable. Standalone previews use default skill timing. Open the applying skill for its timing and VFX Lab playback.

### Status editor

Standalone and linked statuses use the same sections under **Execution**. Select the status itself for its title, category, default duration, description bindings and saved references. All sections share one undo history for that status file.

Review checks linked drafts together. For example, removing Periodic Damage can invalidate an unchanged Damage Over Time effect. Follow the review link to its status picker or restore the behavior. Circular references block preview and saving. If two open status files share an ID, each link selects its own file. Hover over the status heading in Execution to check its path, then fork or relink the conflicting definition.

| Section | What to edit |
| --- | --- |
| Stacking | Choose the reapplication policy. Independent stacks expose a capacity and, for positive capacities, an overflow rule. Merge policies expose potency and duration caps. Changing policy keeps incompatible values visible until you clear them. Stances and empowerments require Refresh. |
| Behaviors | Configure stun, potency-based blocking, the damage rate for Damage Over Time applications and the ordered list of periodic damage, regeneration and mitigation behaviors. Setting a rate alone does not create a tick. |
| Stat modifiers | Choose the stat, operation and amount. Override sets a value once regardless of stack count. The preview and combat tooltip show its value and priority. Higher priority wins, with ties going to the last processed override. Flat adjustments from the original dictionary still apply alongside these entries. |
| Attack bonus | Set the hit condition and bonus for direct Attack skills. Basic attacks do not qualify. A conditional bonus can use a hit formula. |
| Empowerment | On an empowerment, set eligible actions, tag filters, uses and bonuses. Use **New status → Empowerment** to create this resource type. |
| Presentation | Configure display options and combat events. **Edit status visual** and **Edit empowered visual** open the corresponding profile directly. **Mechanics** returns to this section. |
| Reactions | Select a reaction to edit the event, payload roles, requirements and frequency. The selected hook and event filters determine which controls appear. Add payloads under the existing effects branch. |

**Use scaling** starts from the fixed amount. For attack and empowerment bonuses, a fixed fraction of 0.2 becomes 20 percentage points. Stat modifiers keep their original units. **Use fixed** keeps the current base amount and detaches the parameter, including its scaling and formula. Undo restores the original parameter. Review any description bindings that pointed to it.

When changing status fields, update [the section definitions and visibility rules](../addons/skill_workbench/status_forms.gd), field and option hints, validation links and the status coverage in [the skill editor tests](../tests/skill_editor_test.gd). Keep gameplay validation in the existing resource and workbench validators.

Forks copy the latest open draft, including unsaved changes. A fork still gets its own ID and the skill's title. Other external resources remain linked.

If removing or replacing a link leaves an edited status, visual or phase outside the skill, **Review & save** lists those files separately. **Save all listed files** writes the detached edits too. **Save linked only** keeps them pending in this session. You can then relink, review them again, or use **Discard** to abandon all remaining unsaved changes. Undoing the creation of an untouched draft leaves no extra file to save.

## Editing visuals

Select a skill and click **Visuals**. Use **Mechanics** to return to the library. Both views use the same drafts, undo histories and save review. The selector above the tree includes the skill, status documents opened or created in Mechanics, and empowered visuals when available.

1. **Full profile** shows the motif, tint, power, icon and audio settings. Select Casting, Flight, Impact or Persistent to inspect a phase. **New** creates an embedded profile or phase. **Link existing…** connects an existing file. **Unlink** clears the slot. A skill needs a profile to save.
2. Shared files open read-only. **Make local copy** on a component copies the profile and the selected phase into the selected skill or status. Other external phases remain linked. If you want to change the phase for everyone, choose **Edit shared file…** and confirm its path. Review the destination files before saving. Undo and redo operate on the selected file.
3. Select a phase and use **Add component…**. The palette follows the phase's supported types. For example, only Flight accepts Trail and Projectile Body. Select a numbered component to edit, reorder, copy or remove it. **Unique** separates a shared occurrence. Copies get new keys. The two vector fields are X and Y. Commit text with Enter or by leaving the field. Picking a curve or gradient preset replaces that resource and can be undone.
4. **Full profile** plays a sequence. Select a phase to loop it alone, or a component and **Solo** to isolate it. Drag the timeline ruler to pause and scrub. **+1 tick** advances 1/60 second. Edits refresh the paused frame. The silent preview uses fixed actor anchors, a sample hit, approximate light halos and a one-second wind-up for weapon and instant actions. It shows persistent artwork on demand. Battle persistence depends on an active status.
5. **Open VFX Lab** starts the normal game renderer in a separate window with a snapshot of the unsaved skill. Use **Combat simulation** for triggers, weapon visuals, timings and status effects. Check audio, budgets and layer isolation there. Reopen the Lab to take a new snapshot after editing. Its other skills and stress scenarios still use the catalog. Isolated draft playback waits for delayed impacts to finish.

### Timing a component

Select **Full profile** to see casting and flight overlap, followed by impact and persistent artwork. Click a phase bar for its component tracks. The ruler uses 60 ticks per second. Drag the ruler to scrub and use the wheel over the timeline to scroll through tracks.

- Drag an editable bar to change its delay in whole ticks. Drag its right edge to set a component duration. Release to commit a single undoable edit. Escape or right-click cancels a timeline drag.
- A duration of zero stretches the component across the parent phase. Enter zero in Details to restore that behavior. A delayed impact can extend the playback tail. Casting and flight end with the action. Shading marks time beyond the preview window.
- Start with a **Curve**, **Elevation** or **Gradient** preset. Double-click the graph to insert a point, drag to move it, and right-click to remove it. For a gradient, select a stop and click the color swatch. The graph spans normalized time from zero to one. Changes replace the selected field with a private copy.

### Editing event cues

1. Select **Event cues** in a skill or status profile. Choose **Make local copy** or explicitly open the shared file to edit it. Add a cue or use **Caster heal**. Select, copy, reorder or remove individual cues in the list. All matching cues run in order.
2. Set **Event**, **Repeat scope**, **Anchor** and **Source**. Anchor determines where the response appears. Source supplies the origin for directional artwork. Conditions must all match. A miss or rejection requires its explicit condition.
3. Use **New impact**, link a response from content/vfx or content/visuals, or leave only an audio family. **Copy response locally** detaches a linked profile. **Edit response components** opens its impact in the existing phase editor. Shared phases still have their own edit boundary. A cue uses the response's impact or the event fallback. It does not trigger a second cue list.
4. Each cue bar starts relative to its event. Drag it to adjust the visual delay. A gold dot marks an audio request at the event tick. **Replace default visual** suppresses the ordinary visual when a matching cue has a visual, even if its repetition scope suppresses a repeat. Clear it to layer both. Audio-only cues keep the ordinary visual.
5. **Sample** tests the selected event with synthetic flags and roles. Try a repeat, a different recipient, the next tick, a new status application or a new activation. Dim tracks were skipped. Scrubbing reuses the selected sample. **Full profile** shows phase timing separately because battle events depend on actual combat outcomes. Use the Lab to verify that the event occurs, that its roles exist and that the intended audio plays.

For example, open Life Drain → Visuals → Event cues → Heal. Make a local copy, set Visual delay to 0.25 and scrub to tick 15. The recovery appears on the caster. Change Repeat scope to Activation and select Same event again to see the duplicate suppressed.

To try it, open Fireball → Visuals → Impact → Explosion. Make a local copy, pause and scrub to tick 5. Change Radius and compare with Solo off and on. Use Discard to leave the original content untouched.

## Try a two-branch skill

Find [Venom Strike](../content/skills/venom_strike.tres) by searching for Poison. Choose **Duplicate**, name the draft Leeching Venom and confirm its ID. The outline shows a weapon hit with Poison under **Landed hit on surviving target**.

1. Select Poison. Change stacks from one to two. Read the inherited duration and damage rate beside the input. The linked [Poison definition](../content/statuses/poison.tres) stays untouched.
2. Under **HP lost, recover on caster**, choose **+ Recover 25% of hit damage**.
3. Inspect the two sibling branches. A lethal hit can still heal the caster. A landed hit that removes no HP can apply Poison to a survivor. A miss triggers neither. Putting Heal after the hit group at the root would lose the hit context.
4. Compare the preview with the execution outline. Review and save the new skill and AI rule. The header shows **Unregistered** until the author explicitly adds it to a catalog.

This exercise is the first usability test. Without opening the Inspector, can an author build the skill, explain what happens on a killing blow, and identify which changes would affect other skills?

## Workspace design and future extensions

The remaining sections describe the design target. See the [readiness assessment](SKILL_WORKBENCH_ASSESSMENT.md) for background. Drag and drop, a rank scrubber, branching simulations and skill registration review remain proposals.

Use a main screen named **Skills** with resizable panes. In an embedded editor, opening a SkillDefinition from the FileSystem selects its document. Preserve the selected occurrence, scroll and expansion state per document. Keep the selected field visible while the preview updates.

**Library, left.** Index the selected [catalog](../content/catalog.tres) plus loose SkillDefinition files in content/skills. Merge by resource path, flag duplicate IDs and show registration separately from file existence. Include enemy and basic skills. Search title, ID, status, effect type, tags, profession, weapon and scaling attributes. Reuse [SkillLibrary](../party/skill_library.gd) for shared search and relationship filters. Offer New, Duplicate, recent documents and back/forward navigation.

**Execution, center.** A compact header summarizes requirements, costs, timing, targeting and activation. Selecting it opens those fields, including aftercast, weapon speed, authored versus derived tags, and the SkillVisual reference. Keep AI rule selection distinct from inherent targeting. Show a numbered vertical sequence below. Preserve order even when two rows reference the same object. Branch headings name the trigger and recipient. Collapse a group into a one-line summary.

| Actual slot | Editor behavior |
| --- | --- |
| SkillDefinition.effects | Ordered steps per primary recipient. A later top-level TargetedEffect can reach living recipients after a kill |
| HitEffect.hit | One required producer. Only offer effects that produce a hit |
| HitEffect.on_hit | Ordered consequences on the surviving target after a landed hit |
| HitEffect.on_damage_self | Caster consequences after positive HP loss, including lethal hits |
| ConditionalEffect.effects | Indent under the gate. Show prior stacks, prior absence, empowerment or condition. Distinguish prior counts from current counts |
| MultiHitEffect.strike | One repeated subtree. Show the count expression and runtime cap of 64 |
| InterruptActivationEffect.on_interrupt | Run only on a successful interrupt |
| TargetedEffect.effects | Show secondary recipients, filter, optionality, snapshot source and repetition per primary recipient |
| AilmentOperationEffect.destination | One application of a different timed ailment for conversion only |
| ApplyStatusEffect.status → StatusDefinition.reactions → TriggeredReaction.effects | Open a separate event section with roles, filters, counters and payloads |

An insertion button belongs to a specific slot. Search by intent such as “heal” or “repeat”. Offer **Wrap in hit group** on a damage producer, preserving its identity. Support drag, keyboard move, copy, paste, unlink and undo. Preview a move's new trigger and recipient. Reject cycles and incompatible slots before committing. Distinguish **Remove this occurrence** from editing a shared object. Show references and **Make unique** before a shared edit.

**Details, right.** Selecting a row replaces the form in place. A breadcrumb names its parent slot. Put frequent fields first, then scaling, formulas, status references, stable effect key and advanced exports. Show units in labels. Inherited duration is a toggle with the resolved value beside it. Hide irrelevant fields with an explanation when existing data conflicts. Never silently erase hidden values.

**Bottom pane.** Keep a single-line tooltip visible. Expand into Description, Interactions, or Problems. On narrow screens collapse the library first and move Details below the outline. Keep navigation back to the originating row.

## Type-guided creation and conversion

Start **New** with the question “What kind of skill?” Show searchable type choices, an untyped option and a live outline. Allow multiple explicit flags. Render selected flags as removable chips and inherited flags as read-only chips with their source. For example, Flash Enchantment → Enchantment → Spell. Removing an explicit parent that is still inherited should explain why it remains active. Show gameplay tags derived from timing and effects separately.

Use [SkillTypeRegistry](../combat/definitions/skill_type_registry.gd) for identity, inheritance and validation. The middle column below summarizes current constraints. The last column proposes editable starting points. A starter creates ordinary resources once. It never becomes a second definition of the skill.

| Type | Required by current rules | Suggested first controls and outline |
| --- | --- | --- |
| Attack | No additional timing or hit requirement | Weapon speed, weapon damage %, hit group with empty target and caster branches |
| Spell | Energy or energy formula, cast except for Flash | Cast time, energy, choose damage, healing or status |
| Enchantment | Spell plus timed beneficial status | Choose status and recipient, expose duration and potency |
| Flash Enchantment | Enchantment with instant self targeting | Self buff, duration, energy and cooldown |
| Enhancement | Cast and timed beneficial status | Beneficiary, duration and modifiers |
| Imbuement | Both Spell and Enhancement | Energy, cast and lasting weapon benefit |
| Curse | Enemy and timed curse status | Enemy selector, curse, duration and reactions |
| Stance | Timed stance status, instant self targeting | Stance, duration and replacement behavior |
| Shout | Instant | Recipient pattern and immediate effects |
| Signet | No energy or adrenaline costs or cost formulas | Timing, recharge and payload |
| Sigil | Empowerment requiring a tag resolving to Spell | Eligible actions, empowerment and uses |
| Seal | Spell | Cast, energy and payload |
| Buff | Timed beneficial status, incompatible with Spell | Recipient, duration and benefit |

**Changing type** opens a before/after review. Resolve all flags together. Show inherited requirements, conflicts, missing effects and fields that would become inactive. Reuse a qualifying status anywhere in the direct graph. Never count a reaction payload as satisfying a direct requirement. Offer fixes individually and apply the accepted changes as one undoable operation. Keep incomplete drafts editable. Disable validated save while errors remain.

For example, convert Arcane Barrier to Flash Enchantment. Preview **Cast 1.2 s → Instant** and **All allies → Self**. Keep the linked beneficial status, reduction, duration, energy and cooldown. Preserve the dormant cast parameter and show it under Advanced. Adding Signet creates a conflict with Spell's energy requirement. Explain both sources and let the author remove a flag without changing costs. For Spell plus Shout, flag incompatible timing unless Flash applies. Recheck all constraints after each choice.

To avoid duplicating validation logic, first use registry validation as the final check. When adding guided fixes, extract shared structured diagnostics from the registry with a stable code, contributing types and field or slot. Keep the existing string API as a projection. Test the editor against [skill type tests](../tests/skill_types_test.gd), including mixed masks, formula costs and inherited types. Adding a registry entry should make it selectable even before it has a starter.

### Reading an interaction before playtesting

Select a hit group and switch the preview to **Branches**. Highlight eligible steps in place. Label skipped steps with the first failed gate. For the Leeching Venom draft, assuming the caster stays alive and both effects accept their recipients, show the following examples.

| Hypothetical hit | Poison on target | Heal caster |
| --- | --- | --- |
| Miss | Skipped, missed | Skipped, missed |
| Landed, no HP lost, survived | Eligible | Skipped, no HP loss |
| Lost 20 HP, survived | Eligible | Eligible, 5 before healing limits |
| Lost 20 HP, defeated | Skipped, target dead | Eligible, 5 before healing limits |

These examples explain [HitEffect](../combat/effects/hit_effect.gd) gates. They do not predict damage. A collapsed branch should still show its recipient and gate. Keep executed results reserved for a resolver trace. For a usability check, ask an author to convert Arcane Barrier, explain which fields changed, then undo and verify that the original parameter references survived.

## Editing numbers and text

Build one parameter editor around [ScalableParameter](../combat/definitions/scalable_parameter.gd) and the owner's scalable_values() bindings. Use role, unit and owning property together. Distinct fields can share a parameter. Do not persist index-based paths.

- **Base** shows a meaningful unit such as weapon %, stacks, energy or seconds.
- **Scaling** exposes attribute weights, gain, floor and integer behavior. Show a rank scrubber with authored and prepared values side by side. Changing preview ranks never edits the resource.
- **Formula** groups term rows by Add, Increase and More. Each has a subject, field, optional status, coefficient, and optional fixed or relative coefficient scaling. Show percentages for ratios and store fractions. Group additive increases together and multiply More terms individually. Expose minimum and optional maximum. Keep the stored order unless explicitly reordered.
- **Example** starts with Life Drain at zero Hexes ranks. Adding 0.1 × target missing HP to 24 with 60 missing HP yields 30 before mitigation. The heal depends on actual HP lost. Never display 15 as guaranteed healing.
- Filter the picker by use site. Action costs and timing use caster values only. Event amount requires event context. DamageEffect's conditional bonus rejects formulas. Venom Strike's DamageOverTimeEffect uses Poison's rate, while Apply Poison's reaction supplies its own potency through ApplyStatusEffect. Show a field-specific reason for an unavailable option.

**Description** uses the same [tooltip functions](../app/tooltip_content.gd), effect descriptions, scaling text and glossary as the game, with a selectable hero and rule. Separate authored title, catalog discovery hint and generated rules. Clicking a generated clause selects its source where identifiable. For ambiguous composite text use adjacent labeled source rows. Keep the literal game output visible even if it omits a condition. Improve shared wording at the effect source. A per-skill prose override would require a separate runtime decision.

**Interactions** pivots on a status. For Mark, show Mark as producer, Keen Strike as exploiter and Execute as consumer. Clicking a skill jumps to its contributing occurrence. Index each occurrence's links() with its slot path. Show formula dependencies, condition reads and triggered payloads separately from declared relationships. Lock external statuses by default. Show a path, list of users and explicit choices to create, fork or edit a shared definition. A dependency alone cannot predict execution order.

## Keeping the workbenches in sync

When authoring mechanics change, check both the Skills and Visuals screens. Complete the applicable updates in the same change, including [editor hints](#maintaining-editor-hints).

1. **Shared editing.** Check resource creation, defaults, allowed child types, ordering, shared references and validation paths. Reuse runtime rules and shared workbench infrastructure. Remove obsolete choices while preserving existing authored data or providing a tested migration.
2. **Skills.** Check type-driven starters and conversions, execution branches, nested forms, field visibility, AI conditions and rankings. Confirm each invalid configuration links to the correct editable field.
3. **Visuals.** Check component palettes, phase restrictions, timeline timing, event cues, sample events and live preview. Compare affected behavior with battle playback or the VFX Lab. Document any preview limitations.
4. **Regression tests.** Exercise creation and editing through the affected controls, including undo and redo. Save and reopen a representative draft, verify its behavior and check existing content for regressions. Run the [editor compatibility checks](WORKBENCH_INFRASTRUCTURE.md#verification) when shared authoring resources or editor scripts change.

## Maintaining editor hints

Keep field and dropdown explanations accurate in the same change that adds, modifies, renames or removes a field, option or underlying rule. Check the runtime implementation and validator even when the field names and available choices stay the same.

1. Update [field help](../addons/skill_workbench/field_help.gd). Use `COMMON` for shared meanings, `SPECIFIC` for resource-specific meanings and `FIELD_HINTS` for combat values. Explain units, special values, prerequisites and exceptions where relevant.
2. Update [option help](../addons/skill_workbench/option_help.gd) for every affected choice and [Session.hint](../addons/skill_workbench/session.gd) for skill type guidance. Check generated menus, including linked resources, component palettes, cues and preview controls. Remove obsolete entries and preserve the mapping between choices and saved values.
3. Check the field label, input, open menu and selected option in each affected context. Verify that changing the selection or undoing an edit shows the right explanation. For example, weapon damage uses a percentage of Attack while flat damage uses points.
4. Add or update regression tests for the affected meanings and option mappings. Run the relevant [skill editor](../tests/skill_editor_test.gd), [VFX editor](../tests/vfx_editor_test.gd) and [timeline](../tests/vfx_timeline_test.gd) suites alongside the tests for the changed behavior. Coverage checks can detect missing text, but a populated tooltip can still describe an outdated rule.

## Implementation boundaries

1. Prototype an EditorPlugin main screen using split containers, a Tree or custom Control rows, and reusable form scenes. Keep document operations independent of the screen and layout outside .tres files.
2. Use the [phase 1 compatibility audit](EDITOR_COMPATIBILITY.md) to choose which scripts execute in the editor. Test validation, descriptions and visual sampling in the editor. Keep full simulation and playback in the runtime. Verify serialized defaults and references before enabling writes.
3. Use a small registry of slot descriptors for compound effects. Each maps an exported property to cardinality, label, recipient, context and accepted child types. children() flattens away slot meanings. Use exported property metadata for generic leaf forms, with specialized controls where useful. Preserve unknown fields and show unsupported types read-only if safe editing cannot be guaranteed.
4. Keep each draft isolated from cached resources. Clone owned subresources with a memo table to preserve aliases. Keep external dependencies linked and locked. Offer an explicit local copy for external effects. [SkillDefinition.private_copy()](../combat/definitions/skill_definition.gd) deep-copies external resources for simulation and is unsuitable as the default save graph. Use occurrence paths for selection, object identity for sharing and stable keys for scouting. Warn on key changes with encounter references.
5. Record each structural operation as one undoable command, including selection and sharing. Track the saved revision, prompt on close, and detect external file changes before writing. Preserve existing IDs and UIDs on edits. New files get fresh identities. Validate the draft with SkillDefinition.validate() and check affected references in a staged ContentCatalog. Guard malformed graphs before generating text. Link errors to fields when known and keep unlocalized errors at document level.
6. Review and save only the approved skill, status and rule changes through ResourceSaver after a successful staged round trip. Check for external path changes, accidental embedding, lost aliases and unintended writes. Refresh the editor's resource view. Registration is a separate reviewed change listing affected files, catalog skills, playable source, reserve, canonical collectible rule and discovery settings as applicable. Never infer availability from a filename.

## Build order and acceptance checks

1. **Read and round-trip.** Browse all skill files. Inspect Venom Strike, Life Drain and the Mark family. Test an external effect and a shared child referenced twice. Opening and closing leaves the working tree unchanged.
2. **Author a complete skill.** Implement New, Duplicate, header, damage, hit, status, heal, branch operations, undo, validation, description and save. Complete the first session above, reopen, and verify the original skill and Poison file are unchanged. Then recreate [Weapon of Justice](SKILL_WORKBENCH_ASSESSMENT.md#what-a-complete-form-should-feel-like) with its linked status, trigger and AI rule. Verify the shared Blind status stays untouched.
3. **Extend coverage.** Add the remaining slots, formula editor, scaling previews, interaction index and registration review. Compare calculated results against existing dynamic skill and inspection tests. Test invalid contexts, duplicate keys, cycles and canceled saves.
4. **Playtest a draft.** Run an isolated scenario through the shipping resolver. Choose actor, target, ranks, statuses and seed. Show observed HP changes and statuses beside the authored steps. Add diagnostic hooks for skipped branches only if required. Keep hypothetical outcomes visibly separate from recorded events. Never write profile or progression state.
