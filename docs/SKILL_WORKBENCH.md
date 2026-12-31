# Skill Workbench

Design proposal for a Godot editor main screen. No changes to game rules or saved content are assumed. [Content authoring](CONTENT_AUTHORING.md) remains the reference for current behavior.

## First authoring session

Find [Venom Strike](../content/skills/venom_strike.tres) by searching for Poison. Choose **Duplicate**, name the draft Leeching Venom, and confirm a new ID and file path. The canvas shows a weapon hit with Poison nested under **On hit • target survives**.

1. Select Poison. Change stacks from one to two. Read the inherited duration and damage rate beside the input. The linked [Poison definition](../content/statuses/poison.tres) stays untouched.
2. Under **On HP damage • caster**, choose **+ Heal → % of hit damage** and enter 25%. Offer **Copy from Life Drain** as a shortcut to the same effect, initially at 50%.
3. Inspect the two sibling branches. A lethal hit can still heal the caster. A landed hit that removes no HP can apply Poison to a survivor. A miss triggers neither. Putting Heal after the hit group at the root would lose the hit context.
4. Compare the tooltip with the execution outline. Save the draft as a new skill file. The library shows **Unregistered** until the author explicitly adds it to a catalog.

This exercise is the first usability test. Without opening the Inspector, can an author build the skill, explain what happens on a killing blow, and identify which changes would affect other skills?

## Workspace

Use a main screen named **Skills** with resizable panes. Opening a SkillDefinition from the FileSystem selects its document. Preserve the selected occurrence, scroll and expansion state per document. Keep the selected field visible while the preview updates.

**Library, left.** Index the selected [catalog](../content/catalog.tres) plus loose SkillDefinition files in content/skills. Merge by resource path, flag duplicate IDs and show registration separately from file existence. Include enemy and basic skills. Search title, ID, status, effect type, tags, profession, weapon and scaling attributes. Reuse [SkillLibrary](../party/skill_library.gd) for shared search and relationship filters. Offer New, Duplicate, recent documents and back/forward navigation.

**Execution, center.** A compact header summarizes requirements, costs, timing, targeting and activation. Selecting it opens those fields, including aftercast, weapon speed, authored versus derived tags, and the SkillVisual reference. Keep AI rule selection distinct from inherent targeting. Show a numbered vertical sequence below. Preserve order even when two rows reference the same object. Branch headings name the trigger and recipient. Collapse a group into a one-line summary.

| Actual slot | Editor behavior |
| --- | --- |
| SkillDefinition.effects | Ordered independent steps while the recipient lives |
| HitEffect.hit | One required producer. Only offer effects that produce a hit |
| HitEffect.on_hit | Ordered consequences on the surviving target after a landed hit |
| HitEffect.on_damage_self | Caster consequences after positive HP loss, including lethal hits |
| ConditionalEffect.effects | Indent under the gate. Show prior stacks, prior absence, empowerment or condition. Distinguish prior counts from current counts |
| MultiHitEffect.strike | One repeated subtree. Show the count expression and runtime cap of 64 |
| InterruptActivationEffect.on_interrupt | Run only on a successful interrupt |

An insertion button belongs to a specific slot. Search by intent such as “heal” or “repeat”. Offer **Wrap in hit group** on a damage producer, preserving its identity. Support drag, keyboard move, copy, paste, unlink and undo. Preview a move's new trigger and recipient. Reject cycles and incompatible slots before committing. Distinguish **Remove this occurrence** from editing a shared object. Show references and **Make unique** before a shared edit.

**Details, right.** Selecting a row replaces the form in place. A breadcrumb names its parent slot. Put frequent fields first, then scaling, formulas, status references, stable effect key and advanced exports. Show units in labels. Inherited duration is a toggle with the resolved value beside it. Hide irrelevant fields with an explanation when existing data conflicts. Never silently erase hidden values.

**Bottom pane.** Keep a single-line tooltip visible. Expand into Description, Interactions, or Problems. On narrow screens collapse the library first and move Details below the outline. Keep navigation back to the originating row.

## Editing numbers and text

Build one parameter editor around [ScalableParameter](../combat/definitions/scalable_parameter.gd) and the owner's scalable_values() bindings. Use role, unit and owning property together. Distinct fields can share a parameter. Do not persist index-based paths.

- **Base** shows a meaningful unit such as weapon %, stacks, energy or seconds.
- **Scaling** exposes attribute weights, gain, floor and integer behavior. Show a rank scrubber with authored and prepared values side by side. Changing preview ranks never edits the resource.
- **Formula** groups term rows by Add, Increase and More. Each has a subject, field, optional status, coefficient, and optional fixed or relative coefficient scaling. Show percentages for ratios and store fractions. Group additive increases together and multiply More terms individually. Expose minimum and optional maximum. Keep the stored order unless explicitly reordered.
- **Example** starts with Life Drain at zero Hexes ranks. Adding 0.1 × target missing HP to 24 with 60 missing HP yields 30 before mitigation. The heal depends on actual HP lost. Never display 15 as guaranteed healing.
- Filter the picker by use site. Action costs and timing use caster values only. Event amount requires event context. DamageEffect's conditional bonus rejects formulas. Poison owns its rate, so edit stack count. Show a field-specific reason for an unavailable option.

**Description** uses the same [tooltip functions](../app/tooltip_content.gd), effect descriptions, scaling text and glossary as the game, with a selectable hero and rule. Separate authored title, catalog discovery hint and generated rules. Clicking a generated clause selects its source where identifiable. For ambiguous composite text use adjacent labeled source rows. Keep the literal game output visible even if it omits a condition. Improve shared wording at the effect source. A per-skill prose override would require a separate runtime decision.

**Interactions** pivots on a status. For Mark, show Mark as producer, Keen Strike as exploiter and Execute as consumer. Clicking a skill jumps to its contributing occurrence. Index each occurrence's links() with its slot path. Show formula dependencies, condition reads and triggered payloads separately from declared relationships. Keep status definitions read-only with a path and list of users. A relationship is evidence of a dependency, not proof two actions will occur in sequence.

## Implementation boundaries

1. Build an editor-only plugin under addons/skill_workbench using EditorPlugin, split containers, a Tree or custom Control rows, and reusable form scenes. Keep layout and selection outside .tres files. Avoid a second gameplay schema.
2. First prove editor execution on one file. The existing gameplay scripts lack @tool. Test reading exports and round-tripping nested resources inside the editor. Do not assume runtime methods or default constructors run there. If necessary, use a separate headless project process on a temporary draft for validation, descriptions and previews. Pass back plain results keyed by draft revision, discard stale results and surface failures. Verify serialized types, defaults and references before enabling writes. Avoid converting the entire simulator to @tool.
3. Use a small registry of slot descriptors for compound effects. Each maps an exported property to cardinality, label, recipient, context and accepted child types. children() flattens away slot meanings. Use exported property metadata for generic leaf forms, with specialized controls where useful. Preserve unknown fields and show unsupported types read-only if safe editing cannot be guaranteed.
4. Keep each draft isolated from cached resources. Clone owned subresources with a memo table to preserve aliases. Keep external dependencies linked and locked. Offer an explicit local copy for external effects. [SkillDefinition.private_copy()](../combat/definitions/skill_definition.gd) deep-copies external resources for simulation and is unsuitable as the default save graph. Use occurrence paths for selection, object identity for sharing and stable keys for scouting. Warn on key changes with encounter references.
5. Record each structural operation as one undoable command, including selection and sharing. Track the saved revision, prompt on close, and detect external file changes before writing. Preserve existing IDs and UIDs on edits. New files get fresh identities. Validate the draft with SkillDefinition.validate() and check affected references in a staged ContentCatalog. Guard malformed graphs before generating text. Link errors to fields when known and keep unlocalized errors at document level.
6. Save only the chosen skill through ResourceSaver after a successful temporary round trip. Check for external path changes, accidental embedding, lost aliases and unintended writes. Refresh the editor's resource view. Registration is a separate reviewed change listing affected files, catalog skills, playable source, reserve, canonical collectible rule and discovery settings as applicable. Never infer availability from a filename.

## Build order and acceptance checks

1. **Read and round-trip.** Browse all skill files. Inspect Venom Strike, Life Drain and the Mark family. Test an external effect and a shared child referenced twice. Opening and closing leaves the working tree unchanged.
2. **Author a complete skill.** Implement New, Duplicate, header, damage, hit, status, heal, branch operations, undo, validation, description and save. Complete the first session above, reopen, and verify the original skill and Poison file are unchanged.
3. **Extend coverage.** Add the remaining slots, formula editor, scaling previews, interaction index and registration review. Compare calculated results against existing dynamic skill and inspection tests. Test invalid contexts, duplicate keys, cycles and canceled saves.
4. **Playtest a draft.** Run an isolated scenario through the shipping resolver. Choose actor, target, ranks, statuses and seed. Show observed HP changes and statuses beside the authored steps. Add diagnostic hooks for skipped branches only if required. Keep hypothetical outcomes visibly separate from recorded events. Never write profile or progression state.
