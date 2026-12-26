# Early Expedition healing check

## Experiment with double enemy health

Enemy HP is doubled while the party is at levels 1–3, including elites and bosses. Level 4 resumes the existing formula. Damage and action timing use their existing values. The multiplier is an experimental tuning choice.

The same seeds, professions, routes and conditions produced 324 battles per condition in both versions.

| Starting condition | Mean duration, healing only → double enemy HP | Defeats | Mean ending HP |
| --- | --- | --- | --- |
| Full health | 7.29 → 13.27 s | 2 → 9 | 158.8 → 148.6 |
| Half health | 7.85 → 13.95 s | 5 → 9 | 121.6 → 122.3 |

No battle reached the 120-second limit. Cleric had no defeats in either condition. With double HP, Warrior had one defeat and each other profession had two in each condition. Full-health battle times averaged 10.90 seconds for Warrior, 16.03 for Cleric, 13.84 for Ranger, 19.84 for Paladin, 9.34 for Sorcerer and 9.69 for Warlock.

This experiment substantially lengthens battles and increases losses. Longer fights give some wounded builds more opportunity to heal, so mean remaining HP alone does not describe survivability. These solo routes use no allocated attributes, loot or recruits.

The new skills helped wounded heroes recover. Average battle time changed little across the full sample. These results describe automated solo battles. They do not measure how fast combat feels to a player.

| Starting condition | Battles per version | Mean duration before → after | Battles with healing | Defeats |
| --- | ---: | ---: | ---: | ---: |
| Full health | 324 | 7.24 → 7.29 s | 53 → 68 | 3 → 2 |
| Half health | 324 | 7.79 → 7.85 s | 129 → 220 | 7 → 5 |

In the full-health sample, six battles originally ended at 50 HP or less, including defeats. Their average duration rose from 20.00 to 24.64 seconds. The other 318 battles averaged 7.00 seconds before and 6.96 seconds after. The six close fights are too few to predict a win rate.

For example, the Ranger on seed 2, Nightmare, level 3, node 17 originally lost after 16.22 seconds. With Life Flask the Ranger recovered 80 HP and won with 18 HP after 26.05 seconds. The Paladin still lost on that node, surviving 39.32 seconds instead of 24.92. No battle reached the 120-second limit.

## Reproduce the sample

Run from the project root with Godot 4.7.2. The second command starts each route at half health to test recovery under pressure.

```sh
godot --headless --path . --script tools/early_battles.gd
godot --headless --path . --script tools/early_battles.gd -- --wounded
```

The [probe](../tools/early_battles.gd) runs all six professions on seeds 1–12 with 32 nodes, Normal and Nightmare difficulty and no modifiers. Each route takes the first available regular battle by node ID until level 3, defeat or no adjacent regular battle. Heroes use default equipment and no extra ranks, legacy picks, loot or recruits. Health, cooldowns and resources carry over, including level gains. End HP is measured before post-battle recovery.

Compare rows by profession, seed, difficulty, level and node. Divide ticks by 60 for seconds. Healing counts actual HP restored. The two versions produced matching encounter keys for every row. Repeated opening encounters share enemy templates, so these samples are not independent.
