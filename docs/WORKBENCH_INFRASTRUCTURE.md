# Shared workbench infrastructure

Phase 2 provides a headless editing API for the planned [skill and visual workbenches](SKILL_WORKBENCH.md). All scripts under [tools/workbench](../tools/workbench) run in Godot 4.8 editor and runtime. No editor plugin or UI is required. The game still loads ordinary resources and uses its existing validators and resolver.

Changes to shared resources, slots, diagnostics or serialization can affect both editors. Use the [workbench maintenance checklist](SKILL_WORKBENCH.md#keeping-the-workbenches-in-sync) to verify the Skills and Visuals workflows in the same change.

## Editing contract

Open one [document](../tools/workbench/document.gd) per file. Use `Document.open(path)` for an existing asset, or `Document.new(source, destination)` for a new file. The destination must be unused and its directory must exist. Give a duplicated skill or status a new gameplay ID explicitly. The document owns a local copy, including aliased parameters. Its path is available for serialization without claiming the source's cache entry.

~~~gdscript
const Document = preload("res://tools/workbench/document.gd")
const Store = preload("res://tools/workbench/store.gd")

func build_draft() -> RefCounted:
    var doc := Document.new(load("res://content/skills/venom_strike.tres"),
        "res://content/skills/leeching_venom.tres")
    var group: HitEffect = doc.draft.effects[0]
    doc.apply_changes("Identity", [
        [doc.draft, &"id", &"leeching_venom"],
        [doc.draft, &"title", "Leeching Venom"]
    ], "header")
    var heal := HealEffect.new()
    heal.basis = HealEffect.HealBasis.HIT_DAMAGE_PERCENT
    heal.amount = 25
    doc.insert(group, &"on_damage_self", heal)
    return doc
~~~

- Read the draft in forms. Submit changes through `edit`, `insert`, `make_unique` or `apply_changes`. Use serialized property names and matching Godot types. Replace typed arrays with edited copies. Direct mutation bypasses ownership checks, notifications and history.
- Paste nested resources from a cached file with `duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL)`. The document rejects pasting the live subresource itself. This keeps alterations to the pasted branch local and its external dependencies linked.
- Set `selection` to a UI occurrence path. An optional final selection on a grouped command travels with undo and redo. Subscribe to `changed(revision)` to refresh the outline, diagnostics and preview. Discard asynchronous results from older revisions. Use `dirty()` for close prompts. Discard an unsaved document to cancel.
- Use [slot descriptors](../tools/workbench/slots.gd) for child menus, labels and hit context. The same resource can appear more than once. Use paths for selection and object identity for sharing.
- Linked objects are read-only through the owning document. Use `make_unique` to embed a local copy where permitted. To create an independent external phase, create a second document with its own destination and assign its draft to the visual. Edit shared game definitions in their own document only after reviewing users. A status with catalog identity should stay external.
- Use `doc.problems()` for an isolated file. For linked documents, use `Store.inspect(documents)` to get issues keyed by the owning document. For a preview, construct `Store.DraftGraph.new(documents)`, call `inspect(documents)` and only if it returns no issues use the same graph's `project(root)`. Check for a null result before use. The [projection](../tools/workbench/projection.gd) follows draft overrides by file path, preserves shared identities and detects cycles before constructing recursive copies. Outline keys for status selection and undo use document identity, so duplicate gameplay IDs remain separately navigable.

## Saving

Pass the reviewed documents together to `Store.save([skill_doc, visual_doc], "res://content/catalog.tres")`. An empty error array means success. The optional catalog path enables validation of existing registrations against the proposed links. Unregistered files remain unregistered. The [store](../tools/workbench/store.gd) does not change availability, priorities, discovery or progression.

1. Validate the linked batch, including clean consumers of changed resources. Write only dirty documents. Reject duplicate destinations, disk conflicts, invalid roots and failed catalog checks. Catalog validation refreshes external definitions from disk once per path and applies pending files over them without replacing Godot's cached resources. Use the actual catalog when editing registered assets.
2. Stage sibling .tres files, preserve existing UIDs, and assign fresh UIDs to new files. Recheck disk hashes before replacing files.
3. Keep backups until reload, link structure and validation checks pass. Undo failed writes and report any backup that could not be restored. This covers handled errors. A process crash during replacement can still require manual recovery from sibling .bak files.
4. After a successful save the plugin refreshes the editor filesystem and library. The store deliberately avoids replacing live cached objects. Reopen stale documents before continuing. Undo history is per file.

Use `StatusLinks.scan(root, inactive)` to collect every saved reference and mark inactive paths. Keep [status usage](../combat/definitions/status_usage.gd) in sync with the fields each mechanic reads. Registration requires a dependency if any active path from a selected status uses it. Preserve inactive links for editing, serialization and cycle checks until the author explicitly clears them.

[Status impact](../tools/workbench/status_impact.gd) walks reverse links in the projected catalog. Keep this review separate from the final store validation. Update picker compatibility, inactive cleanup, reference navigation, tooltip text and tests when changing status dependencies. Keep [workbench scaling](../addons/skill_workbench/scaling_preview.gd) aligned with scalable bindings, formula term tuning and the [shared story chart](../app/story/scaling_chart.gd).

For [status registration](SKILL_WORKBENCH.md#registering-statuses), create a fresh `Store.Registration` with the catalog path and linked documents. Populate `selected` with reviewed candidate paths and pass the review as the third argument of `Store.save`. The review checks document revisions, disk hashes, duplicate IDs and selected dependencies. The store validates identity against the projected catalog, installs the catalog last and validates again with reloaded documents before releasing backups. The append preserves existing external IDs, ordering, UID and other catalog fields. It expects the project's one-line typed `statuses` array in a text resource and rejects unfamiliar layouts. Use the isolated catalog fixtures in [the registration tests](../tests/status_registration_test.gd) when changing this workflow.

## Verification

Run [the compatibility harness](../tools/audit_editor_compatibility.ps1) and the full suite as described in [the audit](EDITOR_COMPATIBILITY.md#repeat-the-experiment). The [workbench suite](../tests/workbench_test.gd) also runs independently with `--suite=workbench`. It writes disposable fixtures under .godot. The editor comparison checks sampled geometry. Full rendered playback, timeline controls and editor lifecycle tests belong to the UI phases.
