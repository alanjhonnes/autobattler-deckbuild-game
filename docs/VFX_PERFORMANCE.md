# Combat VFX performance

The largest improvement came in fights where multiple casters resolve the same area effect together. In the 9v9 Fireball case the old renderer emitted dozens of separate polygons per fire trail and repeated ground warnings and full bursts at the same location. The new renderer submits each detailed trail as one indexed strip mesh, shares warning glyphs, limits decorative work and reuses playback contexts. All 162 projectile paths still reach their recipients.

## Measurements

Godot 4.8 stable on Windows, D3D12 Forward+, NVIDIA GeForce GTX 1650, 1920×1080 window, VSync disabled, dummy audio. The baseline used the renderer from `ce7a9ce` with the same [driver](../tools/vfx_benchmark.gd) and [scenarios](../app/dev/vfx_scenarios.gd). Each cell shows **baseline → refactor** using the median of three runs. Each run advances one simulation tick per frame, skips 20 warm-up frames and measures the next 120. Captures on the first run happen after sampling at ticks 66, 79 and 103. The full run preceded the final paused-frame and inspector fixes.

Wall time includes waiting for frame submission. Prep measures the synchronous call to the battle screen's process function, including simulation and view preparation. Canvas draw callbacks and backend rendering happen outside that interval. Draw counts are whole-frame engine counters. The GPU field in the raw output covers only the arena stage. None of the times isolate VFX alone.

| Arena | Case | Median frame, ms | p95 frame, ms | p95 prep, ms | p95 draw calls |
|---|---|---:|---:|---:|---:|
| Waystation | idle | 7.89 → 7.83 | 10.28 → 11.05 | 0.74 → 0.75 | 203 → 203 |
| Waystation | standard | 12.18 → 13.47 | 16.13 → 17.32 | 1.48 → 1.75 | 457 → 458 |
| Waystation | fireball | 14.87 → 13.49 | 20.76 → 19.48 | 1.53 → 1.61 | 667 → 667 |
| Waystation | storm | 21.82 → 20.24 | 46.95 → 30.49 | 1.3 → 1.8 | 1843 → 845 |
| Waystation | lights | 92.51 → 40.36 | 2330.76 → 61.2 | 4.21 → 4.26 | 9361 → 1445 |
| Waystation | maximum | 55.16 → 42.2 | 90.67 → 67.77 | 3.72 → 4.01 | 3707 → 2343 |
| Waystation | recovery | 109.1 → 56.36 | 176.58 → 80.43 | 4.19 → 4.27 | 6111 → 2122 |
| Waystation | restart | 11.52 → 15.97 | 45.36 → 57.47 | 30.87 → 39.8 | 368 → 368 |
| Forest | idle | 7.48 → 9 | 10.22 → 11.92 | 0.78 → 0.91 | 140 → 140 |
| Forest | standard | 12.4 → 12.41 | 16.32 → 19.03 | 1.53 → 1.84 | 392 → 394 |
| Forest | fireball | 15.21 → 15.18 | 21.19 → 20.44 | 1.62 → 1.86 | 600 → 601 |
| Forest | storm | 24.36 → 21.28 | 53.29 → 31.09 | 1.35 → 2.17 | 1776 → 782 |
| Forest | lights | 98.25 → 30.58 | 2222.22 → 67.62 | 4.26 → 4.65 | 9290 → 1371 |
| Forest | maximum | 60.43 → 39.75 | 99.87 → 59.54 | 4.26 → 4.21 | 3639 → 2279 |
| Forest | recovery | 107.47 → 57.46 | 172 → 91.77 | 4.01 → 4.72 | 6042 → 2054 |
| Forest | restart | 11.23 → 13.71 | 43.83 → 40.1 | 31.3 → 26.3 | 302 → 303 |

The peak cast, projectile, contact and light counts matched the baseline in every case. The 3v3 storm reached 18 projectiles and 18 contacts. The 9v9 saturation case reached 162 projectiles and 72 contacts. The recovery case reached 198 simultaneous contacts. Comparisons apply to these scripted windows on this machine.

**Limits and follow-up.** Ordinary battles did not show the same improvement. Their p95 preparation cost rose by about 0.3 ms in the full run. A separate three-run repeat measured standard battle p95 at 20.92 ms in Waystation and 30.32 ms in Forest, with the same 458 and 394 draw counts. Restart p95 was 39.35 and 63.46 ms in that repeat. Other local checks ran during parts of the benchmarks. Times varied even for idle frames. Treat these as diagnostics, especially the large baseline stalls. For a release budget, repeat on a quiet target machine with identical power settings, and isolate overlays, scene mounting and lighting before changing detail limits. Heavy fights still exceed a 16.7 ms frame budget.

## Reproduce

Use the Godot 4.8 console executable in `$godot` from the repository root. The default benchmark runs both arenas and all eight measured cases. It prints one JSON record prefixed with `SAMPLE` per run. The optional capture prefix saves PNGs in the ignored `.godot` directory.

~~~powershell
& $godot --path . --windowed --resolution 1920x1080 --audio-driver Dummy --log-file .godot/vfx.log --script tools/vfx_benchmark.gd -- capture=check
& $godot --path . --windowed --resolution 1920x1080 --audio-driver Dummy --script tools/vfx_benchmark.gd -- arenas=forest cases=standard,lights,recovery runs=3 off=lights
& $godot --headless --path . --script tests/visual_runtime_test.gd
& $godot --path . --windowed --resolution 1280x720 --script tests/battle_effects_test.gd
~~~

Use comma-separated `off` values to isolate `ambient` (2D scenery), `combat`, `projectiles`, `lights`, `overlays` or `numbers`. The Lab includes the storm, maximum formation, light saturation and recovery setups plus Arrow Volley, Frozen Battlefield and Empowered Assault. Its inspector reports current casts, paths, detailed trails, contacts, lights, persistent effects, particle allowance used and pool activity. Pool counters are cumulative for the life of the view. Change [budget.tres](../content/vfx/budget.tres) to test limits without altering the encounter.
