# Combat benchmark

The 512-stack case fell from 76.29 ms to 1.67 ms per simulation tick on the test machine. Normal combat stayed near 0.08 ms. The largest bursts still exceed the 16.67 ms available for one tick at 60 Hz. These headless measurements exclude rendering.

## Reproduce the comparison

Run from the repository root with Godot 4.8 stable.

```sh
godot --headless --path . --script tools/combat_benchmark.gd -- --verify
```

The [benchmark](../tools/combat_benchmark.gd) runs two warmups and seven measured trials for each case. A separate untimed trial collects operation counts and checks a signature of ordered events and final state. The optional `--verify` flag returns a failure exit code on any mismatch with the P2 baseline. Changes to the fixtures or game content can change signatures. Investigate the first changed outcome before updating them.

The reference machine ran Windows on an Intel Core i7-10750H with Godot 4.8 stable in headless mode. The baseline is the P2 working tree with the benchmark and counters added, before indexing or new policies. One baseline invocation and three final invocations used the same fixtures. All eight signatures matched in every final run.

## Timing

Times are in microseconds. Each trial averages its steps. The table compares the baseline median with the middle of the three final medians. The range shows those three medians. Each invocation also reports the 95th percentile and peak of individual steps. The final columns show the middle P95 and worst peak across final invocations. For single-operation cases with seven samples, P95 is the slowest sample.

| Case | Before | After | After range | Before P95 | After P95 | Before peak | After peak |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Normal encounter | 83.23 | 76.56 | 75.44–84.23 | 174 | 173 | 1,267 | 1,757 |
| Empty duel | 16.68 | 20.75 | 16.88–28.55 | 30 | 43 | 53 | 231 |
| 64 stacks | 1,353.68 | 227.60 | 225.28–230.30 | 1,883 | 422 | 2,565 | 821 |
| 256 stacks | 18,402.15 | 836.03 | 818.68–1,002.10 | 23,088 | 1,341 | 26,439 | 3,870 |
| 512 stacks | 76,292.05 | 1,670.82 | 1,621.22–1,822.32 | 88,479 | 2,462 | 113,069 | 6,135 |
| Apply 512 | 871,955 | 22,621 | 22,098–23,152 | 909,634 | 25,106 | 909,634 | 29,141 |
| Expire 512 | 872,978 | 17,916 | 17,653–20,458 | 923,189 | 23,986 | 923,189 | 29,953 |
| 12 strikes | 124,734 | 16,617 | 16,049–16,712 | 136,135 | 17,584 | 136,135 | 18,557 |

The normal encounter uses Mark and Execute with priority AI. The empty duel measures 60 idle ticks and showed a small absolute slowdown of 4.07 µs per tick. Its timing varied across runs even with the empty-status fast path. Treat small differences as uncertain. This comparison does not establish a speedup for every encounter.

The steady cases run 60 ticks with staggered Poison, one Freeze per 16 stacks, a damage-taken healing passive and a stack-count read each tick. The application burst resolves two groups of 256 stacks. The expiry burst removes 512 stacks on one tick. The strike case starts with 256 stacks, recalculates damage and applies Poison on each strike. Each burst and the full 12-strike sequence are timed as one step. Setup and trace serialization are outside the measurements.

## Work avoided

| Case | Sorts before → after | Status candidates before → after | Stat recomputations before → after | Formula stack visits before → after |
| --- | ---: | ---: | ---: | ---: |
| Normal encounter | 743 → 9 | 340 → 0 | 215 → 46 | 0 → 0 |
| 512 stacks | 1,980 → 1 | 983,040 → 0 | 1,544 → 9 | 30,720 → 0 |
| Apply 512 | 511 → 0 | 131,328 → 0 | 1,540 → 5 | 0 → 0 |
| Expire 512 | 543 → 1 | 138,592 → 0 | 3,080 → 9 | 0 → 0 |
| 12 strikes | 96 → 12 | 21,990 → 0 | 835 → 10 | 3,138 → 0 |

Candidates count status instances visited while gathering listeners. These fixtures use passive reactions and statuses without matching reaction hooks. Zero candidate visits still allow periodic damage, stat effects and passive reactions. Formula visits count entries scanned for named stack queries. Counts now use indexed reads. Shortest and longest timer queries still scan matching instances.

The remaining burst cost includes individual application events, removal from ordered arrays and immediate reactions. The benchmark checks attribution, event order, amounts, outcome, tick, resources, cooldowns, passive counters and saved status data. The [stacking tests](../tests/status_stacking_test.gd) cover the opt-in policies separately.
