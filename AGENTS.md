# Repository guidance

## Skill and VFX workbenches

Whenever an authoring mechanic is added, changed or removed, review both workbenches and update every affected editing workflow in the same change. Follow the [workbench maintenance checklist](docs/SKILL_WORKBENCH.md#keeping-the-workbenches-in-sync). Verify that authors can configure, validate, preview, save and reopen the affected content, and add regression tests for changed workflows.

Whenever gameplay, AI, validation, VFX playback or authoring behavior changes, review the affected field hints and dropdown options in both editors. Update them in the same change, even when the UI itself is untouched. Follow the [workbench hint maintenance checklist](docs/SKILL_WORKBENCH.md#maintaining-editor-hints) and run the relevant regression tests.

## Game design skill

Use [gamedev-wisdom](.agents/skills/gamedev-wisdom/SKILL.md) when discussing or reviewing difficulty, balance, loot, randomness, encounters, playtesting, game feel, and other design topics covered by the skill. Read the skill before applying it.

Treat its heuristics and case studies as design references. The creator's explicit requirements and decisions govern this project. Keep suggestions distinct from confirmed decisions in docs/GAME_DESIGN.md.
