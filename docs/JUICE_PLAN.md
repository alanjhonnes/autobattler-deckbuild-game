# Hollow Crossing combat, sound, and UI feedback

Help players see when their orders take effect, follow damage and interrupts, and enjoy the final blow before victory appears. Give menus and progression a consistent sound and feel.

## Implementation and verification

Implemented in Godot 4.8. The Story boss finish applies to the Hollow Warden at Hollow Keep and the Vault Sentinel on the last Sunken Vault wave. Other appearances of the Warden use regular timing. Expedition applies the boss finish to the final wave of a guardian or Heart site.

The [sound library](../assets/audio/) contains 24 logical cues, one sustained spell charge, five stereo environments and eight original music loops. The [audio manager](../app/audio/feedback_audio.gd) sets gains and playback limits. Settings default to 85% Master, 65% Music, 85% Combat, 80% Interface, 55% Ambience and 80% Rewards & Results.

Before the dark fantasy audio pass, all 17 Godot test scripts passed, including 4,597 simulation checks, 598 battle effect checks and the [audio tests](../tests/feedback_audio_test.gd). The 80-fight simulation results matched the baseline. A 1280 × 800 windowed check covered the settings screen, paused focus, an interrupt, both finish types at both speeds and a crowded battle. A 46.6-second game recording peaked at −7.6 dBFS with no clipped samples. Listening fatigue over a full run still needs a player session.

## In scope

- Show recent damage with a trailing segment on health bars.
- Make a successful interrupt visible on the interrupted cast.
- Confirm when the player focuses an enemy.
- Give the last enemy’s defeat a distinct impact.
- Coordinate the victory transition with the finishing blow.
- Add interface sounds for menus and controls.
- Add combat sounds for attacks and tactical events.
- Add progression sounds for gains and unlocks.
- Give victories and defeats distinct sounds.
- Add ambient sound to game environments.
- Animate panel transitions in the main menu and general UI.

## Victory pacing

**Use a short finish for regular victories and a more dramatic one for boss victories.** Let players skip either finish. At 2× speed, halve the regular finish and keep more of the boss finish so the impact remains easy to see.

| Victory | 1× | 2× |
| --- | ---: | ---: |
| Regular | 0.35 s | 0.18 s |
| Boss | 1.20 s | 0.80 s |

**Reserve the dramatic finish for Story bosses, Expedition guardians, and the Heart.** Use the regular finish for elites and ordinary fights, including those that end a quest or precede camp. A boss encounter keeps its dramatic finish even if an escort dies last.

**Preserve the pace of regular automatic recaps.** Count the finish toward the existing timer. Give bosses their full finish before the normal recap. Keep manual exits manual.

| Regular automatic victory | Finish | Remaining recap | Total |
| --- | ---: | ---: | ---: |
| [Route](../app/battle.gd) at 1× | 0.35 s | 1.15 s | 1.50 s |
| Route at 2× | 0.18 s | 0.57 s | 0.75 s |
| [Story](../app/story/victory.gd) at 1× | 0.35 s | 4.65 s | 5.00 s |
| Story at 2× | 0.18 s | 4.82 s | 5.00 s |

These are real seconds without pauses or skips. The route timer follows battle speed. Story uses a separate five-second timer. Preserve hover pauses and show the reward controls when the panel appears.

## Sound direction

**Use cinematic dark fantasy sound.** Keep steel, wood and leather distinct in combat. Reserve the deepest impact for a boss kill. Use quieter physical sounds in the menus.

[Crossing](../assets/audio/crossing.wav) plays during exploration, menus and camp. Forest uses Briar, Emerald Steppe uses Gale, Ashlands uses Cinders, Ruins uses Vault, Waystation uses Lantern and Crimson uses Blood. [Siege](../assets/audio/siege.wav) covers unmapped arenas. Scores crossfade over 1.4 seconds and environments over 0.9 seconds. Consecutive battles in the same arena keep the music playing.

Each of 16 combat sound families cycles through three shuffled recordings. The last take cannot start the next cycle. Only accepted triggers consume takes. Wand, staff and scepter have distinct releases. Spells share takes by effect and retain the sustained charge. Existing profiles get the new Music default and retain their other levels.

| Category | Sound palette |
| --- | --- |
| Interface | Soft clicks, paper movement, metallic taps |
| Combat | Slicing blades, arrows in flight, a rising hum during casting and a rush of air on release |
| Progression | Silver coins for gold, a bell and strings for level gains |
| Results | Drums and rising strings for victory, a funeral bell and low brass for defeat |
| Ambience | Wind and birds on the steppe, water in the forest, fire in the mines |

**Provide six persistent sliders in Settings & controls.** Master adjusts the entire mix. Music, Combat, Interface, Ambience, and Rewards & Results adjust their own groups. Progression and victory or defeat cues share Rewards & Results.

## Panel transitions

**Animate navigation and keep edits instant.** Open screens with a 160 ms fade and 8 px rise, close with a 100 ms fade, crossfade tabs over 100 ms, and fade dialogs in with a slight scale change over 140 ms. Keep controls responsive. Character selection, skill changes and attribute edits update immediately.

## Approved implementation

Keep feedback in the presentation layer. The [battle view](../combat/view/battle_view.gd) already processes each new combat event once. Use that same pass for sound and visual cues so refreshing the screen cannot replay them.

| Trigger | Player feedback |
| --- | --- |
| HP falls | A pale segment trails the lost HP for about 400 ms. Ignore fully blocked hits. Clear the trail on healing, death or stage changes. |
| A cast is interrupted | Break the last visible cast bar into fragments and play a sharp sound. Keep the interrupt marker if the bar never appeared. |
| A focus order succeeds | Close brackets around the target and settle into the existing indicator. Use real time so it works while paused. |
| The party wins | Use the victory event to accent the final target once, including a kill from periodic damage. Play the result sound when the panel appears. |

Use one audio manager across screens. Route original music, effects and ambience through the six volume controls. Limit overlapping attacks so interrupts and results stay audible at 2×. Crossfade ambience when the environment changes. Trigger navigation sounds and motion from player actions so rebuilding a panel stays silent.

### Example of a boss victory at 2×

1. An escort falls after the boss. Resolve the fight and save rewards immediately.
2. Show the final impact on the escort for up to 0.80 seconds. A skip reveals the result without activating Continue.
3. Reveal the result, enable its controls and start the applicable countdown. Keep save errors immediately actionable.

## Implementation plan

Keep combat rules, event order, reward amounts and saved run data unchanged. Before editing, check the working tree for ongoing changes to the arena, battle views and controllers. Run the checks in phase 6 once to record existing failures.

### 1. Connect audio settings to playback

Start with one original confirmation sound. Prove that it plays once, responds to the sliders and survives a screen change before producing the full library.

- Add a persistent Godot audio manager in `app/audio/feedback_audio.gd`, registered in `project.godot`. Define five child buses under Master in `default_bus_layout.tres`. Keep a single manager alive across menu changes and suspended battles.
- Expose three operations to the presentation layer. Play a named cue, select an environment, or change a volume. Allow tests to record cue requests without speakers. Simulations and balance tools should never request audio.
- Add six labeled 0–100 sliders to [Settings & controls](../app/main_menu.gd). Apply changes live, mute at zero and convert positive values to decibels. Save on release or after keyboard input settles.
- Extend [the existing profile](../app/main.gd) beside starting speed. Load validated values before opening the menu. Default missing values, clamp outliers and preserve backup recovery. Keep slider changes separate from run saves.

**Pass when** an old profile loads, each slider controls the intended bus, Master affects all five groups, zero is silent and settings survive relaunch. Check keyboard access and layout at the smallest supported window.

### 2. Produce and mix the sound library

Use phase 1 to audition original effects and seamless ambience from the Sound plugin in the game. Store short effects and looping environments under `assets/audio/`. Keep a cue catalog with file, bus, gain, variants, priority and repeat limit. Validate every asset after import.

| Group | First set | Trigger and playback rule |
| --- | --- | --- |
| Interface | Hover, confirm, back, reject, panel open | One response per user action. Suppress hover noise when controls rebuild. |
| Combat | Bow, blade, heavy hit, block, cast, heal, interrupt, focus, finishing blow | Share one charge sound across simultaneous spells, following the most advanced cast. Use a quieter rush for basic magical attacks. |
| Progression | Gold, XP, level up, learned skill, discovery, recruit | Play on confirmed gains or the corresponding reveal. Group simultaneous gains and skip missed ticks when fast-forwarding. |
| Results | Regular victory, boss victory, defeat | Play once as the result becomes visible. A boss cue replaces the regular win cue. |
| Ambience | Moonlit menu and village, steppe, forest, ruins, ashlands | Select by screen or arena. Reuse matching environments and crossfade only on change. |

Start with eight ordinary effect voices, two reserved for priority cues and two pairs of loop players for independent score and ambience crossfades. Collapse repeated identical hits within 60 ms. Tune by ear at both speeds. Keep audio pitch independent of battle speed. Stop stale battle cues on restart or exit.

Connect environment changes through [main navigation](../app/main.gd) and [the arena](../combat/view/arena.gd). Hook progression into [Story rewards](../app/story/victory.gd), [the trainer](../app/story/screen.gd), [Expedition rewards](../app/expedition/rewards.gd), [camp](../app/camp.gd) and the existing discovery notification. Give each gain a single playback owner.

**Pass when** every cue loads, looping has no audible seam, opening a tab leaves the current loop running and a crowded 2× battle keeps high-priority cues clear. Verify that reopening a reward screen cannot replay a gain.

### 3. Animate navigation and connect UI sounds

Use the interface cues from phase 2. Add a shared transition helper to [screen utilities](../app/screen.gd). Integrate [main navigation](../app/main.gd), [Story](../app/story/screen.gd), [Expedition](../app/expedition_controller.gd), [party editing](../party/party_editor.gd) and [the Codex](../app/skill_codex.gd).

- Compare the old and new screen, tab or dialog identity before starting motion. A rebuild of the same view stays still. Connect sounds once to shared button creation and cover custom controls separately.
- Animate a visual wrapper so layout containers retain their positions. Make outgoing content ignore input immediately. Cancel old tweens on rapid navigation and restore final opacity, scale and position on resume.
- Preserve keyboard focus, scroll position and suspended battle state. Give a specific action sound precedence over the generic click. Keep programmatic updates and automatic Continue silent.

**Pass when** the agreed timings apply to navigation, rapid Back and reopen leave one interactive screen, and ten consecutive attribute edits produce no panel motion or duplicate clicks.

### 4. Add combat feedback

Use phase 2 combat cues. Add transient state to [combatant cards](../combat/view/combatant_view.gd), reuse [battle effects](../combat/view/battle_effects.gd) for fragments, and dispatch cues from [the event cursor](../combat/view/battle_view.gd).

- **Damage memory.** Draw the trailing segment behind actual HP. On repeated damage, decay from the current trail edge toward the new HP. Handle damage over time, partial blocks and multiple events in one frame. Reset on bind, stage change, healing and death.
- **Interrupt.** Cache cast bounds, fill and skill identity while visible. On a successful interrupt, break only the matching bar and stop its charge effect. The simulation may already have cleared the action. Use the existing marker and sound if no matching bar was drawn.
- **Focus.** After [the focus handler](../app/battle.gd) accepts a new living target, draw a brief inward bracket motion and play one cue. Clear immediately on deselection, replacement or death. Ignore rejected input. Use real time for focus and battle time for damage and cast effects.

**Pass when** a blocked hit leaves no false damage, a cancelled cast cannot break the next cast bar, and focus works while paused. Repeated refreshes must leave cue counts unchanged.

### 5. Coordinate the final hit and victory screen

Combine phases 3 and 4. Assign the finish type before resolving the fight, while the current encounter is still available.

1. Add a regular default to [battle sessions](../app/battle_session.gd). Mark Story boss waves explicitly in [Greenvale content](../content/story/greenvale.gd) and read them in [Story sessions](../app/story/session.gd). Use the Hollow Warden at Hollow Keep as the first example. Check other named encounters against their mission role before tagging them. In [Expedition](../app/expedition_controller.gd), require the last fight of a Boss site. A unit name alone never determines timing.
2. On a victorious `BattleEvent.END`, use its target for a single stronger contact sound and a brief arena-only camera impulse. Let the existing dissolve finish. Give bosses a longer settling motion and stronger accent. Keep the HUD still. Avoid a second generic hit sound on the same impact.
3. In [battle playback](../app/battle.gd), separate the finish from the result reveal. Set the reveal gate before calling `session.finish()`, since completion listeners run immediately. Resolve and save once. Continue advancing final effects even when there is no next stage. Defeats and save errors bypass the victory delay.
4. Gate the default result drawing and Continue controls together. In [Story](../app/story/controller.gd) and [Expedition](../app/expedition_controller.gd), keep resolution immediate and defer only the successful reveal. Start XP animation and result audio once. Clear pending callbacks on restart, exit or replacement.
5. Use the timing table above. Subtract only elapsed regular finish time from the applicable recap. Convert route time once to its speed-adjusted clock. Keep Story in real seconds. Pass leftover frame time forward once. Preserve [Continue hover behavior](../app/continue_button.gd). Consume the skip input before enabling Continue.

**Pass when** every timing row is within one rendered frame in a controlled test. Verify a boss dying before its escort, a poison finish, simultaneous deaths, an elite, a final manual return, a failed save and a skip on the reveal frame. Each win must resolve once.

### 6. Verify the integrated experience

Run the repository’s [Godot test commands](./CODE_ARCHITECTURE.md) after importing assets. Use the same seeds and builds as the baseline.

| Test file under `tests/` | Coverage |
| --- | --- |
| `run_tests.gd` | Existing combat, Story and Expedition suites. Compare event order, outcomes, rewards and progression. |
| New `feedback_audio_test.gd` | Catalog, routing, mute, voice limits, duplicate suppression and loop changes using recorded requests. |
| `menu_test.gd` | Old profiles, slider persistence, focus, rapid navigation and resume. |
| `battle_effects_test.gd` | HP trail geometry and resets, interrupt fallback, focus and single final impact. |
| `battle_scene_test.gd` | Route timing, pause, hover, skips, restart and travel at 1× and 2×. |
| `story_scene_test.gd` | Boss tags, five-second timing, XP reveal, manual exits and save retry. |
| `expedition_menu_test.gd` | Guardian and Heart finales, elite exclusions, reward selection and save recovery. |

Run scene scripts individually with `godot --path . --headless --script tests/<file>.gd`. The main runner does not include them. Use isolated test profiles.

Finish with a visible, audible playthrough. Capture a crowded fight, a paused focus change, an interrupt and both victory types at each speed. Listen through a full ambience loop and a scene change. Compare a long run with the baseline for added waiting, audio fatigue and growing player or tween counts. Record failures and final tuning values before sign-off.
