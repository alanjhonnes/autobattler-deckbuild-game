# Enemy Workbench

Open **Enemies** in Godot's main workspace. The enabled plugin shares the Skills document store, AI forms and validation. The right pane describes the current draft. It does not run a battle or render the actor.

## First enemy

1. Choose **New enemy** and enter an unused lowercase file ID such as `marsh_guard`. Names can change independently of IDs. New enemies start with Raid, the guard weapon and the escort actor.
2. In **Overview**, name the enemy and fill in library metadata. Role, classification, tags, description and scouting notes do not alter combat or replace mission text. Search also matches skills and weapon paths.
3. In **Attributes**, set health, armor, resources and speed. Press Enter or move focus to commit a value. In **Equipment & look**, select a weapon, actor, passive and optional basic visual. Customize actor tint to copy the actor locally. New enemies and variants can own a local weapon with customized damage and attack time. Existing catalog units require registered weapons and skills.
4. In **Abilities & AI**, select a basic attack and add priorities in evaluation order. Use the arrows to move entries. The first available rule with a valid target wins. Manual-only rules are skipped. Basic attack is last. A matching shared AI preset is linked when available. **Customize AI** copies a rule into the enemy while keeping the skill linked. All conditions must pass and rankings break ties in order.
5. **Skills ↗** opens the shared skill. Use **Visuals** there to edit its effects. Changes to shared files affect other users. To fork a skill use Duplicate in Skills. Save any enemy drafts and **Reload** the enemy library after adding or changing external assets.
6. **Review & save** lists all dirty documents and their known consumers. Saving checks all enemy drafts and the existing catalog together. Undo and redo apply to the selected file. **Discard** abandons its unsaved changes.

## Variants

Select a saved base and choose **New variant**. For example, set Maximum health to Multiply and enter 1.5. A 200 HP parent gives 300 HP. Editing the parent to 250 HP updates the variant preview to 375 HP, even before saving. Add and Multiply follow the parent. Replace fixes the value. Integer stats round after applying the operation.

**Reset** restores inheritance. Remove hides an inherited ability until restored. Ability overrides follow slot IDs across parent reordering. Reordering on a variant fixes its order and appends newly inherited slots. Restore base order to follow the parent again. Variants have one base. Duplicate keeps that relationship. **Make independent** creates a new standalone copy using the current effective values and keeps external assets linked.

## Registration and scope

New files live in `content/enemies/`. Existing non-playable templates remain in `content/units/`. The directory-based enemy registry in [enemy_variant.gd](../combat/definitions/enemy_variant.gd) resolves both into combatants indexed by ID. Archive excludes an entry from lookup without deleting files or breaking direct references. Variants can still inherit from archived bases.

Saving does not append to the player content catalog or place an enemy in an encounter. Story and expedition generation still use their existing templates and scaling. Editing those original templates affects their consumers. Expedition can replace health and other attributes. The reference list covers current Greenvale missions, expedition templates, standalone encounter files and direct variants.

Run `godot --headless --path . --script tests/run_tests.gd -- --suite=enemy_editor` for the focused regression suite. The editor compatibility audit also exercises saving and reopening in tool mode.
