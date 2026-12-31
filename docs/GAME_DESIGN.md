# Party Autobattler

Game design document · v0.43 · Prototype draft

## Game overview

Create one starting unit, then build a party of up to three units whose skills complement each other in real-time battles. Build around each member's professions, attributes, active skills, and optional build-defining passive. Set the order in which the AI considers skills and reserve any skills you want to activate yourself. During combat, you can command any party member to use an equipped active skill as soon as they are free to act. After each fight, you can revise the build or continue with your current setup.

The core is a multi-member party autobattler against enemies, presented on a 2.5D stage with the party on the left and enemies on the right. The systems, counts, and names below are working proposals for the first playable version.

## Story mode · confirmed decisions

Each mode chooses its own progression, encounters and rewards. In Story mode, start in a village with one character. Accept a quest to clear the road, open the road on a solo run through the grasslands, then return for a companion and buy a skill. Field two heroes in the next mission.

Travel on a world map and revisit earlier areas. Locations can offer repeatable fights, consecutive dungeon encounters or a scripted boss. A mission sets the active party limit directly. A larger mission can field everyone recruited so far. The three-person limit in the older proposals below does not apply to Story.

Recruit through quests, exploration, village opportunities and milestones. Each companion starts at a level suited to their region. All deployed heroes earn XP on victory, including fallen heroes. Reserves earn none. The catch-up bonus uses both roster and enemy levels. A trainer purchase permanently unlocks a skill for every eligible party member, including future recruits.

Award battle rewards immediately and quest rewards once on completion. On defeat, keep previous rewards, reset the dungeon and return to the village. Village recovery is free and complete. An interruption restarts the unfinished battle from its starting state.

Players spend and refund each hero's attribute points freely from Party → Attributes. Level gains increase the available budget. Ranks stay unspent until the player chooses them.

Victories reveal gold and fill an XP bar for each participant. Level-ups highlight the level change, health gain and new attribute points. Players can skip the reveal or continue immediately. When another fight follows, the five-second countdown and progress bar start as soon as the victory screen appears. Hovering over Continue pauses the countdown. Clicking Continue or letting the timer expire starts the walk to the next fight. Combat time stays paused during the walk.

### Greenvale playtest settings

Each level requires more XP. The first five advances cost 100, 150, 225, 325 and 450 XP respectively. The increase grows by 25 XP each step until level 20. Battle rewards and catch-up bonuses stay the same.

The selected hero must qualify to learn a skill. Once learned, any eligible hero can equip it regardless of level.

| Trainer tier | Gold | Requirement | Example |
| --- | ---: | --- | --- |
| Basic | 30 | Level 1 | Sweep |
| Advanced | 80 | Level 3 | Heavy Blow |
| Expert | 180 | Level 5 | Berserker's Fury |
| Master | 400 | Clear the Hollow Keep quest | Nightfall |

The first region tests a village, two hunting areas, a mine and a keep. Each visit starts at fight one. Windward Grasslands and Alderwood each have four fights, the Ember Mines have nine and Hollow Keep has five. Each route leads straight from the quest into two more stages. Completing the quest stage grants story credit even if the party falls later. The party fully recovers resources between stages and carries resources between fights within a stage. Active effects persist across both transitions. Their timers pause during rewards and travel. Returning to the village clears them. Prices, XP rates, the between-fight health floor and party limits are tuning choices for playtesting. Compare the first meaningful upgrade in each mode, then check whether a dungeon defeat encourages a new formation or repeated easy fights.

The Sunken Vault is a separate optional route in Windward Grasslands. Enter solo or bring one companion for ten consecutive fights with limited recovery. Each win awards 10 gold and 22 base XP. The final fight pairs the Vault Sentinel with two bombardiers. Defeat returns the party to the village with earned rewards and resets the dungeon.

## Expedition · confirmed prototype decisions

Expedition is a separate mode. Adventure keeps its 80-fight route. These decisions govern Expedition where older proposals below differ.

### Explore the atlas

Start at a sanctuary near the edge of a procedurally generated 3D world. Each seed places 24–40 nodes across Verdant Forest, Ashlands and Arcane Ruins. Mountains, rivers, paths, encounters and regional positions vary. The final boss occupies the central source of corruption. Three regional guardians are optional.

Choose any unexplored node adjacent to cleared territory. Backtracking is free. Terrain, biome boundaries and bosses are visible from the start. Nearby locations show full previews and locations two links away show their type. More distant ordinary nodes stay hidden.

The seven node types are Battle, Elite, Boss, Camp, Recruitment, Event and Treasure. A recruitment opportunity must be reachable within three stops, including the recruitment node itself. Companions can also join through events, prisoner rescues and guardian rewards.

Combat nodes play a sequence in one arena using Adventure’s walking transition. Battles have three fights, Elites have four, and Bosses have five, including regional guardians. Elite and Boss nodes build toward their named encounter in the final fight. A loss at any point ends the Expedition. The location pays out XP and rewards and advances Threat only when the sequence is cleared.

### Threat and the final battle

Map size, difficulty and the player's selection from five modifiers determine the exploration budget. Each completed node adds one Threat. Inspecting, moving through completed territory and preparing the party are free. The player can challenge the final boss as soon as a path opens. At full Threat, resolve the last stop and face the boss even if the route is incomplete.

Corruption spreads unevenly from the center. Each global threshold strengthens every remaining enemy. Only battles, elites and regional guardians can receive additional local corruption effects and improved rewards. The final boss uses global scaling alone.

### Build a company

In New Expedition, choose an optional secondary profession from the other unlocked starting classes. Choose a weapon from either profession. Edit skills to set up to five distinct skills in priority order, drawn from the hero’s starter kit and compatible Expedition discoveries. Changing profession or weapon removes incompatible skills from the starting bar.

After defeating a guardian or the Heart, choose an optional starting passive from the hero’s primary profession. It occupies a separate slot. Secondary professions do not grant access to passives.

Start with one hero. Field up to three and keep unlimited reserves. Swap reserves at camps. All heroes share one level, including new recruits. Every recruit's skills immediately join the shared pool. Each copy can be equipped by one eligible hero at a time, even when its prior owner is in reserve.

After victory, every hero has at least 20% of maximum health. Health above that floor, energy, adrenaline and remaining cooldowns carry between fights. A lost battle ends the run, even with healthy reserves. Relaunching during a combat node restarts its first fight with the original party state, enemy sequence and reward roll.

Discovered skills and completed milestones survive defeat. Temporary heroes, equipment, resources and exploration reset. Challenge modifiers improve run rewards and victory unlock opportunities. Permanent progression expands skill, profession, equipment and world options without permanent stat increases.

### Playtest assumptions

Tune the early fights around the party’s resource carryover and the final fight’s difficulty.

The current implementation counts the final boss in map size and excludes it from the budget calculation. Try 60%, 50% and 40% of the remaining nodes on Normal, Hard and Nightmare. Accelerated Corruption multiplies this by 0.8. Round up once. Thresholds fall at each quarter. Test full camp recovery, the current XP curve and reward breadth against direct and exploratory routes. Neither a specific run duration nor a win rate is fixed.

## Design pillars

- **Build the party as a team.** One member can set up another member's attack, buy time for a slow skill, or cover a weakness in an ally's loadout.
- **Let the encounter define a good build.** A strong party has a clear win condition and enough protection, recovery, or disruption to make it work. Different enemies should reward different tradeoffs.
- **Make results explainable.** The player should be able to predict their opening plan and see which action, missed opportunity, or enemy threat decided the fight.

## Core loop

At the start of a new run, the player assembles a single starting unit. Choose its primary profession, an optional secondary profession, up to five eligible active skills and an optional unlocked passive. The five-skill limit applies to starting selection. The unit can equip up to eight active skills as its options expand during the run.

1. **Scout.** Preview the enemy lineup and signature attacks. Show who an attack can hit and how to recognize its wind-up.
2. **Prepare.** Review the formation, skill bars, build-defining passives, automatic skill priorities, and attribute ranks. Allocate points at setup and redistribute them at camps.
3. **Fight.** Both sides act automatically in real time. The player can call a party-wide focus target or activate a skill from any party member's bar. Skill loadouts are locked during the fight.
4. **Review.** Show the result, remaining health, and a short event log. Highlight events that explain the outcome, such as a bonus attack that triggered or a charged attack that went uninterrupted.
5. **Continue or rebuild.** Recruit party members after boss victories or major milestones while the party has fewer than three units. Return to preparation whenever there is another fight. In the proposed expedition, victory advances the party and defeat ends the expedition. In the practice route a win advances automatically. Players can return to party setup and choose any fight as the starting encounter.

## Professions, attributes, and skill bars

Each unit can equip **up to eight active skills and one build-defining passive** in a separate slot. The active bar holds reusable abilities that the AI can use or the player can activate directly. The passive takes effect automatically according to its own rules. *Guild Wars* is the reference for selecting and activating skills from a limited bar. [Guild Wars skill-bar reference](https://wiki.guildwars.com/wiki/Skill_bar)

### Professions and skill acquisition

Each character has a fixed primary profession. For the starting unit, the player sets that profession at run creation. Completing a meta-progression event permanently enables the secondary profession system for new runs. A unit's secondary profession expands its attributes and skill options. Which combinations are allowed, how additional units gain secondary professions, and whether a secondary profession can change during a run are open.

The initial roster has six professions. A unit can equip one weapon type granted by either of its professions. The primary profession supplies the default weapon. With three units and both profession slots available to each, a party can cover all six by choosing a different profession for each primary and secondary slot.

| Profession | Weapon type | Combat focus |
| --- | --- | --- |
| Warrior | Two-handed sword | Attacks and self-defense |
| Cleric | Scepter | Ally buffs, healing, ailment and curse removal, and minor offensive spells |
| Paladin | Two-handed hammer | Hammer stuns and support for allies or the whole party |
| Ranger | Bow | High single-target damage, conditions, stances, and interrupts |
| Sorcerer | Staff | Offensive and supportive magic |
| Warlock | Wand | Curses, blood magic, disruption, and interruption magic |

The Cleric's support and minor offense take inspiration from the *Guild Wars* Smiting Prayers line, which includes spells that combine cleansing with damage. Healing, buffs, and removal of ailments and curses are the Cleric's main contributions. [Smiting Prayers reference](https://wiki.guildwars.com/wiki/Smiting_Prayers)

**Weapon requirements.** Individual skills can require a specific equipped weapon type. A skill without a weapon requirement can be used with any weapon if the unit otherwise qualifies. Most spells have no weapon requirement. Specific, more powerful spells can require a staff or wand. For example, a Warrior with Sorcerer as their secondary could cast an eligible spell with no weapon requirement while wielding a two-handed sword. A staff-required spell would need a staff.

Players earn active and passive skills as rewards or buy them from skill trainers. Hybrid and single-attribute skills use the same acquisition paths. Skills acquired for a run are held as individual copies in a shared party pool. Each copy can be equipped in one slot at a time. Between fights, the player can freely move a copy to another eligible unit. Equipping the same active skill or passive on two units at once requires two copies. The profession and attribute requirements for equipping individual skills are open.

### Build-dependent sustain

Warriors and Rangers can invest skill slots in self-sustain. Bringing a healer frees those slots for offense or utility. The following values are prototype tuning. Both skills are instant self-targeted actions available in Practice reserve, Story training and Expedition rewards. Neither changes starter bars.

| Skill | Effect | Automatic use | Cost and cooldown |
| --- | --- | --- | --- |
| Warrior · Endure Pain | For 6 s, heal for 30% of actual HP lost to each direct hit you survive. Coexists with a stance. | Below 85% HP | 4 adrenaline, 15 s |
| Ranger · Apply Bandage | Remove up to 3 newest ailment stacks. Restore 30 HP plus 12 per stack removed, including the base heal when clean. | Below 70% HP | 4 energy, 8 s |

### Expedition starter healing

Only the hero chosen at the start of an Expedition receives the extra skill by default. Later recruits and Practice keep their existing builds. Clerics already have Heal and Warlocks keep Life Drain. The first balance pass leaves health totals, damage and combat speed unchanged.

| Starting priority, highest first | Automatic use | Cost and cooldown | Self-healing |
| --- | --- | --- | --- |
| **Lion's Fortitude** → Execute | Below 70% HP | 3 adrenaline, 10 s | 30 HP plus 3 per Strength rank |
| Disrupting Shot → **Life Flask** → Mark | Below 70% HP | 5 energy, 12 s | 40 HP plus 4 per Wilderness Survival rank over eight one-second ticks |
| Hammerfall → Rally → Sacred Ward → **Replenishing Strike** | Below 90% HP | 5 energy, 5 s | 240% weapon damage. A damaging hit heals 10 HP plus 1 per Valor rank, including on a killing blow. |
| Arcane Barrier → **Arcane Renewal** → Fireball → Flame Lance | Below 80% HP | 5 energy, 12 s | For 8 seconds, heal for 50% of energy spent on subsequent successful skills, plus 5 percentage points per Channeling rank. |

The AI checks the caster's health. Arcane Renewal pays out once per completed cast, even if it affects several targets. Free actions, interrupted or canceled skills and the buff itself give no healing. Active effects and remaining cooldowns carry over between fights.

All four skills can appear as regular rewards and legacy unlocks. Starting heroes can equip compatible secondary heals from their discoveries. Each starting skill has one copy. Additional copies can come from recruitment and rewards during the run.

### Armor and energy regeneration

| Primary profession | Armor | Hit reduction | Energy per second |
| --- | ---: | ---: | ---: |
| Paladin | 100 | 50.0% | 2 |
| Warrior | 90 | 47.4% | 2 |
| Ranger | 70 | 41.2% | 3 |
| Cleric, Sorcerer, Warlock | 50 | 33.3% | 4 |

Armor reduces direct hits by `armor / (armor + 100)`. Combine base and bonus damage, subtract active flat protection and Guard, then round the damage remaining after armor to the nearest HP. Poison, Bleed, Burn and Withering Hex bypass armor. Armor and energy regeneration stay fixed as heroes level up or change secondary professions.

### Attribute points and ranks

Each unit receives a fixed allotment of attribute points per level. The player freely distributes that unit's points across attributes from its primary and, once selected, secondary profession. Both professions draw from the same unit-level point budget. At setup and scheduled camps, players can refund and reallocate any of that unit's spent attribute points for free, using the rank costs of the new allocation.

Raising an attribute by one rank costs more at higher ranks. As the price of the next rank rises, the player can choose between deepening a specialty and buying several lower ranks in other attributes. This encourages varied and hybrid builds. Show the unit's unspent points and the next rank's cost in the editor. The [progression table](../content/progression.tres) follows the reference [level budgets](../../skill-node-roguelike-rpg/scripts/data/units/default_leveling_table.tres) and [rank prices](../../skill-node-roguelike-rpg/scripts/data/professions/default_investment_cost_table.tres). Each hero starts with 13 points at level 1 and has 200 at level 20. Each group of four ranks costs 3, 4, 5, 6 and finally 7 points per purchase. Rank 20 costs 100 points in total.

### Adventure progression

Choose a starting party level from 1 to 20. The party shares XP, including fallen members. Each four wins grant one level to the cap. The first threshold is 2,000 XP, each gap grows by 600, and level 20 requires 140,600 cumulative XP. Award one quarter of the scheduled gap per fight. Defeat grants no XP.

Each level grants 40 maximum HP and the new total attribute budget. Living heroes gain 40 current HP, preserving their missing health. Fallen heroes stay down. Skills improve through attributes. For example, Marksmanship improves Venom Dart’s direct hit and Wilderness Survival improves its poison.

An adventure defaults to 80 fights. Fix enemy levels at departure using the starting party level plus one per four preceding encounters and an authored encounter offset, bounded to levels 1–20. Offsets leave the XP schedule unchanged.

Camp after victories 10, 20, 30, 40, 50, 60 and 70. A final preparation camp follows victory 76, when even a level-one start reaches level 20. Revive fallen heroes, restore HP and energy, reset adrenaline and clear cooldowns at each camp. Spend banked points or refund ranks before continuing. Victory 80 or any defeat ends the run.

Every victory saves the next fight or pending camp. Confirming camp saves allocations. Resume within the session keeps live actions. Reopening the game resumes at the last completed boundary. Editing a starting party keeps the adventure separate. Restart returns to the original starting build.

### Attribute scaling

Each skill is associated with one or more attributes. Individual skill parameters can scale independently, so investment in a hybrid skill can improve different parts of the same action. For example, **Fire Sword** could scale as follows.

| Skill parameter | Scaling attributes |
| --- | --- |
| Direct hit damage | Sword Mastery and Fire Mastery |
| Burn stacks applied | Fire Mastery, Channeling |

Sword Mastery would increase the direct hit. Fire Mastery would improve both the hit and the burn. The exact scaling curves are open. In preparation, show each parameter's governing attributes and its current value so players can see what an investment would improve.

### Build-defining passive

The tutorial begins with a few battles fought using active skills. Defeating its first boss awards one predetermined introductory passive for the starting unit's chosen primary profession. When handing it out, explain what the passive changes and which equipped skills can benefit from it. The timing of passive acquisition in subsequent runs can vary with their rewards and trainers.

The Ranger's introductory passive remains open. In the prototype, Opening Shot stays the default. When a Ranger gains access to passives, Wild Strikes and Stance Dancing are also available as alternatives in the same slot. Wild Strikes restores 2 energy once per action that successfully inflicts any ailment. Stance Dancing grants 50% increased damage to the next damaging attack skill on stance entry, including manual replacement. Repeated entries refresh one charge. Starting the skill consumes it. Basic attacks, spells and non-damaging interrupts leave it intact. These amounts are provisional. The one-stance limit applies to every profession.

The Warrior's introductory passive, **Warrior's Endurance**, restores energy to the Warrior when an adrenaline-cost skill resolves. An interruption cancels resolution, so the Warrior forfeits the energy return. Include at least one adrenaline-cost skill in the Warrior's starting active skill pool so players can use the passive immediately after earning it. Tune the amount restored in the playable prototype.

The Cleric's introductory passive, **Cleric's Blessing**, restores a small amount of health to a unit whenever the Cleric successfully applies a buff to it. For a buff that affects several units, each successful recipient receives the heal. Include at least one buff in the Cleric's starting active skill pool so players can try the passive after earning it. Tune the heal amount in the playable prototype.

Each primary profession can offer multiple build-defining passives. A unit can equip one at a time, drawn from its primary profession's passives. Between fights, the player can swap in an eligible passive copy from the run pool. The passive should change which skills and allies are worth pairing with the unit. For example, a proposed Warrior passive could make the first weapon hit against each burning enemy apply Mark. The Warrior could apply Burning with Fire Sword, then exploit it with a follow-up hit, or bring a different weapon skill and rely on an ally to apply Burning.

### Prototype party

The party is capped at three units for the initial design. Build Warrior, Cleric, and Ranger first for the playable prototype. Use a full party of these three professions to test synergies after recruitment. Each member has a basic attack for the AI to fall back on. The skills below are prototype candidates.

| Prototype profession | Combat contribution | Sample choices |
| --- | --- | --- |
| Warrior | Holds the front slot and turns setup into damage | Brace to Guard itself, use Execute for bonus damage against a marked target, or equip a sweeping sword attack |
| Cleric | Keeps the party fighting through damage and harmful effects | Heal an injured ally, cleanse ailment stacks, or buff an ally before a dangerous attack |
| Ranger | Sets up priority targets and interrupts casts | Apply Mark to a priority target, interrupt a wind-up with a bow attack, or adopt a stance and apply an ailment |

A candidate hybrid skill for the prototype is a Warrior sword strike that deals damage and heals the Warrior if it lands. Sword Mastery would scale the hit, and a Cleric healing attribute would scale the recovery. This tests independent scaling within the first three professions.

Each side's combatants stay anchored to their starting formation slots for the fight. Lunges, leaps, and other animation movement are visual. Combat uses the anchored slots for formation, targeting, and area effects.

The prototype party formation has one exposed front slot and two rear slots. Standard single-target enemy attacks favor the occupied front slot, then the first living rear slot in a fixed order. Specific skills can target the back line or everyone. The formation preview shows those exceptions next to the relevant enemy action.

Skills specify their effects, legal targets, activation timing, cooldown, and any resource costs or other requirements. Start with three reusable effects. **Mark** is a cleansable ailment. Each stack adds 10% to hit damage taken after mitigation. Periodic and indirect damage are unaffected. Execute benefits from all stacks before consuming them. Keen Strike preserves them. **Guard** reduces the next damaging hit and then expires. **Interrupt** cancels an active charge. Execute deals bonus damage to a marked target and base damage otherwise.

### Skill synergies

Describe each effect by its interaction with a status. A single skill can have several interactions. Checking a target or starting a wind-up never changes its statuses.

| Relationship | At resolution | Example |
| --- | --- | --- |
| `produces` | Applies a status | The Ranger applies Mark. Reapplying it adds independently timed stacks. |
| `exploits` | Gains a bonus and preserves the status | Cinder Strike can benefit from Burning on successive hits while it lasts. |
| `consumes` | Gains a bonus and removes the status once | Execute combines its base and bonus damage in one hit. A second Execute deals base damage unless the target was marked again. |

The reference RPG uses [synergy tags](../../skill-node-roguelike-rpg/scripts/systems/skill/skill_definition.gd) to describe potential combinations. Its [conditional damage effect](../../skill-node-roguelike-rpg/scripts/systems/skill/effects/status_conditional_damage_effect.gd) checks for a status without removing it. Translate that behavior as `exploits`, even when the original skill lists the synergy under `consumes`. Cinder Strike is a comparison case for testing.

### Ailments, curses, and stances

- **Ailments** are common harmful effects that can stack. Each stack has its own duration and expires independently. For example, applying Poison again adds a new stack with its own timer while existing stacks keep their timers. Each ailment cleanse specifies how many stacks it removes. It removes eligible stacks in reverse order of application, starting with the newest.
- **Curses** are distinct, individually defined harmful effects that are generally stronger than ailments. Reapplying the same curse refreshes its duration without adding a stack unless the curse explicitly defines a different rule. Ailment removal and curse removal target their respective categories. A skill can explicitly remove effects from both categories.
- **Stances** are limited to one per unit. A new stance replaces the current stance.

### Stackable ailments

Mark lasts 5 s by default. Marksmanship scales the Mark skill’s stack count. A landed hit from the skills below applies one base stack. Skills scale the number of stacks and can override the default duration. Poison deals 10 damage/s for 5 s (50 total per stack) from Venom Dart, Toxic Bite and Venom Strike. Poison, Bleed and Burn each tick once per second on each target, bypassing armor and direct-hit protection. Later stacks join the shared schedule and expire independently. On natural expiration, pay any remaining fraction of an interval in proportion to its duration. Early removal grants no final tick. Sum all contributing stacks of the same ailment before damage modifiers and rounding. Each tick produces one damage number and one set of reactions. The oldest contributing stack owns the tick and kill credit. The damage meter splits actual HP lost in proportion to each source’s contribution. Each Blind stack multiplies direct hit chance by 0.75. Roll per target before block, including damaging spells. A miss leaves Guard and Mark intact and skips on-hit effects. Each Freeze stack multiplies attack and cast speed by 0.8 when starting an action. An action already underway keeps its completion time. Neither ailment affects periodic damage, recovery or cooldowns.

Initial tuning values before attribute scaling

| Skill | Profession | Direct damage | Ailment per stack | Duration |
| --- | --- | --- | --- | --- |
| Lacerate | Warrior | 240% weapon damage | Bleed deals 6 damage/s | 10 s |
| Ignite | Sorcerer | 10 | Burn deals 14 damage/s | 3 s |
| Blinding Shot | Ranger | 10 | Blind reduces hit chance by 25% | 5 s |
| Frostbolt | Sorcerer | 10 | Freeze reduces attack and cast speed by 20% | 5 s |

Each costs 6 energy and has a 4 s cooldown. Lacerate uses weapon timing. The other three take 0.5 s to cast with 0.35 s aftercast. Strength scales Lacerate's hit and Tactics scales its Bleed. Fire Mastery scales both parts of Ignite. Marksmanship scales Blinding Shot's hit and Blind stacks. Channeling scales Frostbolt's hit and Freeze stacks. Blind and Freeze percentages stay fixed.

One icon groups all stacks of the same ailment. Its outline tracks the next expiry. Hover to see the combined effect and the remaining time. For example, two Blind stacks leave 56.25% hit chance before block and two Freeze stacks leave 64% of the unit's previous speeds.

### Profession stances

Each stance occupies one regular active slot. It requires its profession in either slot and accepts any weapon. Stances are instant, self-targeted and cost 5 energy with an 18-second cooldown and no aftercast. Duration is 6 seconds plus 0.2 seconds per rank, reaching 10 seconds at rank 20.

| Profession | Stance | Effect | Duration attribute |
| --- | --- | --- | --- |
| Warrior | Berserker's Fury | +30% weapon damage | Strength |
| Warrior | Gladiator's Defense | 50% weapon attack block chance. Blocking a weapon attack deals 15 damage to the attacker through armor and Guard. | Tactics |
| Warrior | Battle Rage | +1 adrenaline per landed basic attack | Strength |
| Warrior | Flurry | +50% attack speed, −25% weapon damage | Strength |
| Ranger | Hunter's Fury | +33% attack speed | Marksmanship |
| Ranger | Tiger's Reflexes | +33% attack speed and +20% cooldown recovery, including its own cooldown | Marksmanship |
| Ranger | Monkey's Agility | 40% chance to block direct hits plus 1 percentage point per Wilderness Survival rank (provisional) | Wilderness Survival |
| Cleric | Divine Protection | 35% chance to block a direct hit and its on-hit effects | Protection |
| Paladin | Iron Resolve | +100 armor | Valor |
| Sorcerer | Arcane Acceleration | +50% cooldown recharge rate | Channeling |
| Warlock | Dark Focus | +40% cast speed | Disruption |

The AI waits until no stance is active. A manual order can replace the current stance as soon as the hero is free to activate a skill. The old cooldown continues. Stances end on expiry, replacement or death. Ordinary buffs coexist with them. Practice includes one copy of each stance in reserve. Expedition offers them through rewards and legacy choices. Starter bars stay unchanged.

Speed bonuses apply when an action starts. Weapon damage and armor are evaluated at impact. Arcane Acceleration advances every running cooldown, including its own, by 1.5 ticks per simulation tick. Divine Protection rolls independently for each direct weapon or spell hit, including area hits. A successful block prevents damage and on-hit effects, preserves Guard and Mark, and grants no damage-based healing or adrenaline. Separate interrupts still resolve. Periodic damage bypasses block.

## Run progression and meta-progression

### Recruitment

The starting unit gains teammates after boss victories and other major milestones. Recruitment offers appear only while the party has fewer than three units. Recruits arrive with fixed primary professions and a ready-to-use active skill bar. Once passives are introduced, recruits can also arrive with a passive from their primary profession. The player can edit a recruit's loadout between fights using the same run skill pool and rules as the other units. For the prototype, each active skill and any passive on a recruit's starting loadout adds a copy to the run pool already equipped to that recruit.

**Proposed recruit choice.** Offer up to three candidates at a recruitment milestone and let the player choose one. Show each candidate's primary profession so the player can look for a missing role or a synergy with their current build. The smaller choice pool still allows different recruits across runs.

### First tutorial boss

Warrior, Cleric, and Ranger face the same first tutorial boss. Each starting profession must be able to beat the encounter using its own starting skill options before it receives its introductory passive. The boss uses a powerful signature skill with a visible wind-up that the player can interrupt. The skill's effect, timing, and the boss's other actions are open.

### Skill access across runs

**Current run.** A skill earned or purchased during a run is available for the rest of that run. When the run ends, the acquired skill leaves the run's skill pool.

**Permanent unlock.** Completing the secondary profession event enables secondary professions for new runs.

**Starting skill unlocks.** Finding or unlocking an active skill during a run makes it permanently available for selection in eligible starting loadouts. Discovery is enough to earn that eligibility. At run creation, selected active skills enter the new run's skill pool. Skills can also be acquired through the usual rewards and trainers during the run.

**Trainer discounts.** A previously unlocked skill can qualify for a discounted purchase when offered by a skill trainer in a later run. Which prior unlocks qualify and how much they reduce the price are open.

## Active skill types

A skill may have zero or more types. Each interaction checks a skill once, including when several of its types match. Only defining traits are mandatory. Costs, durations and cooldowns remain design choices within those rules.

| Type | Meaning |
|---|---|
| Attack | Uses a weapon. May use a fixed wind-up, weapon speed or instant timing. |
| Spell | Magic with a cast time and energy cost. Flash Enchantment overrides the cast time. |
| Stance | Powerful combat posture. One active at a time, typically short with a longer cooldown. |
| Shout | Instant, usually a minor party benefit or enemy penalty. |
| Signet | Costs no resources and typically has a long cooldown. |
| Sigil | Empowers Spells. |
| Enhancement | Takes time to prepare and adds lasting effects to weapon hits or skills. |
| Imbuement | Magical weapon effect. Counts as both Spell and Enhancement. |
| Curse | Applies lasting harmful effects to enemies. Can also be a Spell. |
| Enchantment | Spell granting a timed benefit. |
| Flash Enchantment | Instant, self-only Enchantment. Costs low to medium energy and usually grants a minor effect with an end trigger. |
| Seal | Powerful Spell with a high energy cost and long cooldown. |
| Buff | Timed nonmagical benefit. May be instant or free. |

Lasting effects inherit Stance, Sigil, Enhancement, Imbuement, Curse, Enchantment, Flash Enchantment and Buff when present. Each application can override that choice. The original skill retains its full identity. An end effect fires once on expiry, consumption, depletion, cleansing or replacement. Refreshing, partial use, death, cleanup and checkpoint restoration do not cause an end effect.

Blinding Shot is an Attack with a fixed wind-up. Arcane Renewal is a Flash Enchantment. Nightfall is a Seal. Apply Bandage, Brace, Lion's Fortitude and Mark remain untyped. A basic attack counts for Attack interactions unless a rule specifically requires an equipped skill.

### Weapon effects and Sigils

Each recipient can have one physical Enhancement and one Imbuement at the same time. Imbuement takes the magical slot even though it also counts as Enhancement. Reapplying the same skill refreshes it. Applying another skill in the same slot replaces the previous effect. The AI favors empty slots. Manual commands can replace an effect.

Different Sigils can affect the same Spell. Each matching Sigil spends one charge at activation. Unmatched Sigils keep their charges. Reapplying the same Sigil refreshes its duration and charges. For example, Withering Hex can benefit from Amplification, Celerity and Torment together.

Radiant Weapon and Consecrated Weapon heal on landed hits, including killing blows. Delayed weapon healing leaves Sigil of Compassion available for a direct healing Spell.

The AI uses Aim for the Eyes! when a living enemy is Blind. It reserves Fear No Evil! for a cursed ally or at least two living party members at or below 60% HP. It prepares Sigils when an eligible automatic Spell is ready, has a valid target and is affordable after paying for the Sigil. It attempts interrupts only when they can resolve before the target action. Manual activation remains available.

#### New skills and prototype tuning

Costs are energy unless specified. Times are seconds at rank zero. Only Signet of Disruption scales its cooldown. The table below lists rank-zero effects. A zero activation time means instant. A zero duration means there is no separate timed benefit. Weapon bonuses use landed Attack hits, including basic attacks. Aim for the Eyes! only boosts equipped Attack skills.

| Profession | Skill | Type | Attribute | Target | Cost | Cast | Cooldown | Duration | Effect |
|---|---|---|---|---|---|---|---|---|---|
| Warrior | Hold the Line! | Shout | Tactics | all | 2 adrenaline | 0 | 10 | 5 | Gain 20 armor. |
| Warrior | Signet of Vigor | Signet | Strength | self | 0 | 1.5 | 25 | 0 | Heal 35 HP and gain 1 adrenaline per living enemy. |
| Warrior | Sharpen Blade | Enhancement | Strength | self | 5 | 1 | 20 | 18 | Weapon hits deal 5 additional damage. |
| Ranger | Apply Poison | Enhancement | Wilderness Survival | self | 8 | 1.5 | 22 | 15 | Weapon hits apply Poison for 3 damage per second for 4s. |
| Ranger | Aim for the Eyes! | Shout | Marksmanship | all | 4 | 0 | 12 | 5 | Attack skills deal 20% more damage against Blind enemies. |
| Ranger | Signet of the Hunt | Signet | Marksmanship | enemy | 0 | 1 | 20 | 0 | Apply three Mark stacks for 6s. |
| Cleric | Signet of Mercy | Signet | Devotion | ally | 0 | 1 | 25 | 0 | Heal 30 HP or 60 below 35% health. |
| Cleric | Sigil of Compassion | Sigil | Devotion | self | 3 | 0 | 12 | 10 | Next healing Spell heals 50% more and costs 3 less energy. |
| Cleric | Radiant Weapon | Imbuement | Protection | ally | 8 | 1 | 20 | 15 | Restore 4 HP per weapon hit. |
| Paladin | Fear No Evil! | Shout | Inspiration | all | 6 | 0 | 18 | 5 | Remove one Curse per ally. Gain 10 armor. |
| Paladin | Signet of Retribution | Signet | Valor | enemy | 0 | 1.5 | 20 | 0 | Deal 25 damage plus 10 per injured living party member. |
| Paladin | Consecrated Weapon | Imbuement | Valor | self | 8 | 1.5 | 20 | 15 | Weapon hits deal 6 extra damage and heal the most injured ally for 2 HP. |
| Sorcerer | Sigil of Amplification | Sigil | Channeling | self | 4 | 0 | 10 | 10 | Next damaging Spell deals 50% more damage. |
| Sorcerer | Sigil of Celerity | Sigil | Channeling | self | 5 | 0 | 15 | 15 | Next two non-instant Spells activate 50% faster. |
| Sorcerer | Flame Weapon | Imbuement | Fire Mastery | ally | 10 | 1.5 | 22 | 15 | Weapon hits apply Burn for 4 damage per second for 3s. |
| Warlock | Signet of Disruption | Signet | Disruption | enemy | 0 | 0.25 | 22 | 0 | Interrupt an activation and regain 5 energy on success. |
| Warlock | Sigil of Torment | Sigil | Hexes | self | 4 | 0 | 12 | 10 | Next Curse Spell applies Curses for 75% longer. |
| Warlock | Vampiric Weapon | Imbuement | Hexes | ally | 8 | 1.5 | 20 | 15 | Steal up to 5 HP per weapon hit. |

#### Attribute gains for the 18 skills

Use the attribute in the preceding table. Add the listed gain per rank and round count values once to the nearest integer, with halves rounding up. Keep fractional seconds and percentages. Percentage gains are percentage points. Unlisted values stay fixed.

| Skill | Gain | Rank 20 |
|---|---|---|
| Hold the Line! | +2 armor | 60 armor |
| Signet of Vigor | +2 healing | 75 HP |
| Sharpen Blade | +0.5 damage | 15 per hit |
| Apply Poison | +0.2 s Poison | 8 s per stack |
| Aim for the Eyes! | +1.5 points | +50% damage |
| Signet of the Hunt | +1 Mark at ranks 5, 10, 15 and 20 | 7 stacks |
| Signet of Mercy | +2 healing before doubling | 70 HP, 140 below 35% |
| Sigil of Compassion | +2.5 points | +100% healing |
| Radiant Weapon | +0.3 healing | 10 HP per hit |
| Fear No Evil! | +1 armor and +0.15 s | 30 armor for 8 s |
| Signet of Retribution | +1.5 base and +0.5 per injured ally | 55 + 20 per injured ally |
| Consecrated Weapon | +0.4 damage and +0.15 healing | 14 damage and 5 HP |
| Sigil of Amplification | +2.5 points | +100% damage |
| Sigil of Celerity | +2.5 points | +100% cast speed |
| Flame Weapon | +0.2 Burn damage/s and +0.05 s | 8/s for 4 s |
| Signet of Disruption | -0.4 s cooldown and +0.25 energy restored | 14 s and 10 energy |
| Sigil of Torment | +3.75 points | +150% Curse duration |
| Vampiric Weapon | +0.25 life stolen | 10 HP per hit |

#### Playable combinations and automatic use

These 30 skills are available in practice and the collectible pool. Starter bars and starting knowledge are unchanged. The following figures document the current **prototype tuning** for playtesting. Costs are energy and cooldowns are seconds at rank zero. The automatic thresholds are preferences for the AI. Manual commands still respect the underlying target and resource requirements.

| Profession | Skill | Cost / cooldown | Rank-zero effect | Automatic use |
|---|---|---|---|---|
| Warrior | Final Thrust | 5 / 7 | Deal 180% weapon damage. Spend your active Stance on resolution for another 140%, even if the attack then misses. | Aim to land during the final 2s of a Stance. |
| Warrior | Bloodlust | 5 / 18 | For 6s, weapon hits against Bleeding foes restore 8 HP. | No Stance, HP at most 90% and a Bleeding enemy. |
| Warrior | On My Mark! | 4 / 12 | Apply 2 Mark stacks to one enemy and give each ally 1 adrenaline. | Target fewer than 2 Marks. |
| Warrior | Serrated Edge | 5 / 20 | For 15s, weapon hits against Bleeding foes add Bleed for 6/s for 3s. | Physical slot open and an enemy Bleeding. |
| Warrior | Unbreakable | 4 / 14 | Gain 40 armor for 4s or until an equipped Attack resolves. | HP at most 60%. |
| Ranger | Pinning Shot | 5 / 6 | Hit for 120% weapon damage. If Marked, add 2 Freeze stacks for 4s. | Prefer more Marks. At least one must last until impact. |
| Ranger | Spread Out! | 5 / 15 | Allies gain 25% weapon attack block for 4s. | An ally at or below 85% HP. |
| Ranger | Barbed Arrows | 7 / 22 | For 15s, weapon hits inflict Bleed for 3/s for 4s. | Physical slot open. |
| Ranger | Signet of Venom | 0 / 20 | Extend every Poison stack by 3s. | At least 3 stacks at resolution. |
| Cleric | Reversal of Fortune | 6 / 10 | Block the next direct hit within 5s. Heal 30 HP when the effect ends. | Incoming hit during the protection window or HP at most 80%. Prefer lower HP. |
| Cleric | Signet of Purity | 0 / 20 | Remove up to 3 ailment stacks and heal 10 HP per stack. | Prefer more removable stacks, then lower HP. |
| Cleric | Last Prayer | 4 / 12 | Gain 15 armor for 4s. Heal the most injured ally for 35 HP when it ends. | An ally at or below 75% HP. |
| Cleric | Renewing Light | 7 / 12 | Heal 8 HP/s for 8s, then restore 5 energy. | Lowest HP ally at or below 75%. |
| Paladin | Judgment | 6 / 7 | Hit for 160% weapon damage plus 40% for each of up to 3 Enchantments on the caster. | At least 2 Enchantments at impact. |
| Paladin | Stand Together! | 5 / 14 | Enchanted allies gain 25 armor for 5s. | At least one enchanted ally. |
| Paladin | Signet of Conviction | 0 / 20 | Heal 20 HP per distinct beneficial type, up to 80 HP. | HP at most 70% and a beneficial type at resolution. |
| Sorcerer | Shatter | 7 / 7 | Hit for 30 plus 20 per Freeze stack and spend up to 4 on a landed hit. | At least 2 stacks at impact. |
| Sorcerer | Combustion | 6 / 8 | Detonate all Burn stacks for their pending damage. | At least 40 pending damage or enough to kill. |
| Sorcerer | Frost Weapon | 10 / 22 | For 15s, weapon hits inflict Freeze for 2s. | Prefer faster weapons with an open Imbuement slot. |
| Sorcerer | Arcane Discharge | 4 / 12 | Gain 20 armor for 4s. Deal 25 indirect damage to the current enemy when it ends. | HP at most 80%. |
| Sorcerer | Seal of Winter | 18 / 32 | Hit all enemies for 45 and apply 3 Freeze stacks for 5s on hit. | At least 2 living enemies. |
| Warlock | Spiteful Spirit | 7 / 12 | For 8s the victim takes 12 damage per completed Attack, including basic attacks. | Prefer faster weapons and avoid refreshing. |
| Warlock | Doom | 9 / 16 | Deal 90 damage when the 8s Curse ends, including early removal. | Target at least 50 HP and avoid refreshing. |
| Warlock | Devour Hexes | 6 / 10 | Consume up to 3 distinct Curses, newest first. Heal 10 HP and deal 30 damage per Curse. | Prefer more distinct Curses, at least 2 at resolution. |
| Warlock | Signet of Corruption | 0 / 25 | Apply one Poison, Bleed and Burn to a Cursed enemy for 5s, dealing 3, 3 and 4 damage/s respectively. | Prefer the longest remaining Curse that survives the cast. |

#### Cooldowns, conditional damage and hit counters

These five entries complete the group of 30 above. The same rank-zero tuning conventions apply.

| Profession | Skill | Cost / cooldown | Rank-zero effect | Automatic use |
|---|---|---|---|---|
| Warrior | Signet of Discipline | 0 / 25 | After a 0.5s cast, advance all equipped Stance cooldowns by 6s. Tactics reduces the Signet cooldown by 0.4s per rank. | A Stance will still have at least 6s of recharge work left at resolution. |
| Ranger | Predator's Focus | 5 / 18 | For 6s, each equipped Attack gains 15% damage per Mark on its target, capped at 45%. Marksmanship adds 0.2s per rank. | A living enemy has Mark, an Attack skill is equipped and no Stance is active. |
| Ranger | Hunting Instinct | 5 / 16 | For 8s, the first landed weapon hit on each enemy adds 2 Mark stacks. Wilderness Survival adds 0.2s per rank. | At least two living enemies. |
| Paladin | Weapon of Justice | 8 / 20 | Imbue an ally for 15s. Every third landed weapon hit applies Blind for 4s. Valor adds 0.25s per rank to the Imbuement. | Prefer faster weapons with an open Imbuement slot. |
| Warlock | Seal of Despair | 18 / 32 | Curse all enemies for 8s. They receive 50% less healing and deal 15% less direct damage. Hexes adds 0.1s per rank. | Two or more enemies, or one with an equipped direct or delayed heal. |

Hunting Instinct and Weapon of Justice count basic attacks and individual landed hits. Misses and blocks do not advance either counter. Justice counts across targets. A killing third hit completes the cycle. Predator's Focus leaves Mark stacks intact and excludes basic attacks.

## Skill activation and resources

Use the real-time action lifecycle and skill resource model from `skill-node-roguelike-rpg`. [Reference combat design](../../skill-node-roguelike-rpg/docs/GAME_DESIGN.md)

- **Activation.** Cast skills use an authored wind-up affected by cast speed. Weapon skills use the weapon's attack time, adjusted by the skill and attack speed. Each combatant can have one timed action in progress. Manual and automatic instant skills resolve immediately during a cast or weapon attack without changing its target or completion time.
- **Aftercast and cooldown.** When a skill resolves, apply its effects and start its own cooldown. A skill can also impose an aftercast delay on its user. Timed actions wait for aftercast to finish, while eligible instant skills can execute during aftercast. Interrupts apply to an active wind-up.
- **Energy and adrenaline.** Each member has a capped energy pool that regenerates over time and a capped adrenaline pool that builds by one per completed damaging Attack or basic attack. Skills can cost energy, adrenaline, both, or neither. Check affordability and pay all costs when activation begins. Queuing or rejecting a command spends nothing. An interrupted skill keeps its committed costs and starts its cooldown.
- **Route resources.** Starting or restarting a route gives each hero full health and energy, zero adrenaline and ready skills. After an ordinary victory, carry the remaining health, energy, adrenaline and skill cooldowns into the next fight. Apply level gains before the next fight. Defeated heroes stay down until camp. Regeneration and cooldowns advance only during combat.

### Action timing and payment

Use the RPG’s [activation rules](../../skill-node-roguelike-rpg/scripts/systems/action/action_runtime.gd), [resource pools](../../skill-node-roguelike-rpg/scripts/systems/units/unit_state.gd), [interrupt effect](../../skill-node-roguelike-rpg/scripts/systems/skill/effects/interrupt_activation_effect.gd) and [aftercast state](../../skill-node-roguelike-rpg/scripts/systems/action/action_aftercast_state.gd) as the basis for these rules.

1. Check the user, target, timing, cooldown and both pools. If either cost is unaffordable, spend neither. Pay once at the start of an accepted action. An instant skill pays its own costs and starts its own cooldown and any aftercast. Its aftercast delays the next timed action without pausing the current one.
2. A successful cast resolves its effects once. Its slot begins cooldown and its user begins any aftercast. A completed damaging Attack or basic attack grants one adrenaline regardless of timing, hit count or target count. A Spell earns adrenaline only if it also counts as an Attack.
3. An interrupt must resolve strictly before the target finishes its wind-up. A tie is too late. An interrupted cast keeps its spent resources and begins cooldown. Its effects, adrenaline gain and aftercast never occur.
4. Aftercast belongs to the user and continues if the target dies. It cannot be interrupted. An eligible instant skill can resolve during it. If that skill has its own aftercast, both delays run independently and timed actions wait for both to finish.

## Automatic combat, focus orders, and manual overrides

Combat runs continuously. Each combatant acts independently when free to act. Each party member's equipped skills have a player-set priority and can be reserved for manual use. Manual commands take precedence over that member's automatic choices.

- **Default AI.** Use authored behavior profiles based on the reference game's rules and target selectors. A rule selects suitable targets and checks conditions such as missing health, an active cast, or an existing status. For example, a heal prefers the ally with the lowest health percentage, and an interrupt looks for an enemy actively using a skill. The AI chooses the highest-priority eligible equipped skill and falls back to a basic attack. Players adjust priorities and reserve skills for manual use. Default profiles handle conditions and targeting. [Reference AI evaluator](../../skill-node-roguelike-rpg/scripts/systems/ai/ai_rule_evaluator.gd)
- **Party focus.** The player can designate a living enemy for the party to prioritize during combat. Each member continues to choose skills using their own priorities and default AI rules.
- **Prototype focus behavior.** For each new automatic enemy-targeted action, prefer the focused enemy if it meets the skill's targeting rules and AI conditions. Otherwise, use the usual target selection. Ally-targeted skills, active casts, and explicit targets on manual commands follow their normal rules. The focus order lasts until replaced, cleared by the player, or the target is defeated.
- **Manual activation.** Choose any party member, a ready skill, and a target where needed. The command takes priority over the member's next AI choice and starts as soon as the member can use it. Manual commands share the same casting, cooldown, cost, and legal-target rules as AI activations. An authored AI condition guides automated choices, such as when to heal. The player can use the heal manually whenever its activation requirements are met.
- **Prototype queue behavior.** Keep one pending command per member. A new valid command replaces their pending command. Timed commands wait for the current activation and any aftercast to end. Instant commands can execute on the next simulation tick during either. Recheck costs, cooldown, and target when the command can start. If it has become invalid, show why, clear it, and resume automation. Automation also resumes after a successful command.
- **Interrupt window.** Show the target enemy's wind-up. An interrupt takes effect if it resolves before the charged attack completes. In the Bombardier encounter, the enemy begins its own recovery on interruption.
- **Resolution.** Battles end when one side has no living units. Tune fight duration in playtests.

### Two encounter tests

| Encounter | Enemy pressure | Build decision |
| --- | --- | --- |
| Bombardier and escorts | The Bombardier winds up an attack that hits both rear slots. It has the highest attack stat in its group. | Call focus on the Bombardier and pair the Ranger's Mark with the Warrior's Execute. Give the Ranger's interrupt high automatic priority or reserve it for manual use. If the charge resolves, the Cleric can heal an injured ally. |
| Burrower swarm | Several low-health foes attack frequently and apply stacking Poison to the front slot. | Give the Warrior a sweeping attack and use Brace to stay alive. Prioritize the Cleric's cleanse to remove Poison stacks. The Ranger can bring direct damage or an ailment stance build when Mark has less payoff. |

## Battle presentation

Use *Final Fantasy Resonance* as a reference for pixel-art characters against dimensional scenery, layered lighting, and an angled view of the battlefield. Give this game its own silhouettes, arenas, palette, and interface. [Square Enix visual reference](https://www.square-enix.com/finalfantasyresonance/en_US/)

```text
                 Distant scenery and atmosphere

     Rear ally                                      Enemy rear
                 Front ally       Open ground   Enemy front
     Rear ally                                      Enemy rear

                  Near ground and foreground detail
```

- **Stage and camera.** Show 2D pixel characters on 3D terrain from a fixed, slightly elevated side view across all encounter sizes. The party faces right and enemies face left. Automatic presets place up to three units per side in any one visual row. Front is nearest the opposing team, followed by middle and back. Stagger units within a row so silhouettes and health bars stay distinct. Combat still uses the original front and rear slots for targeting.
- **Roots of the World Tree.** Fights 1–10 and the walks between them take place on a moonlit forest path. Oversized mossy roots frame the clearing. Cyan and amber mushrooms cast pools of light on the ground and ferns. Golden fireflies drift through falling pollen. Colossal trees fade into blue mist, with a faint glow in the cracks of their bark. Keep ambient light quieter than skill effects.
- **Flooded waystation.** After the first camp, the party walks into the waystation. Warm lanterns and cool moonlight reflect in the shallow pools.
- **Emerald Steppe.** The default battlefield is a sunny plain with a lone oak, rolling hills and distant mountains. Wind moves the grass and wildflowers at the edges. Keep the open center quiet and the foreground clear of combat silhouettes.
- **Combat readability.** Show health, energy, adrenaline and skill activation above each unit. Let players click the sprite or its nameplate to select or target it. Click a hero to open their skills. Keep the compact DPS meter below the arena. Give the party's focus order a distinct indicator so it can be read alongside the Mark status and individual skill targets. Telegraph charged attacks on both the enemy and the intended targets. Pair color with icons and motion cues.
- **Screen flow.** Use the arena during combat and travel between fights. Keep scouting and formation setup in the party editor. Show professions, attributes, passive, active skills, priorities, and manual-only settings in the loadout editor. During combat, let the player switch between party members' skill bars quickly. Show energy, adrenaline, cooldowns, current activation or aftercast, and any pending command. After the recap, let the player proceed with the current build or return to the editor.

## Architecture example

The practice DPS meter shows each hero’s contribution. Press **M** or use the button beside the table to switch to the scrollable battle log. Team DPS stays visible in both views. At the end of combat the meter expands to include team totals. The recap compares the result with the previous completed attempt at the same encounter in this session. Restarting an unfinished attempt preserves that comparison.

- DPS and HPS divide actual damage dealt and HP restored by elapsed combat seconds, including time after a hero falls. Pausing and playback speed do not change these averages.
- Damage includes direct hits and periodic damage to enemies, capped at remaining HP. Share is the hero’s fraction of team damage. Taken is HP lost before any subsequent healing.
- Blocked credits the hero who supplied Aegis or Guard. Cleansed counts individual stacks removed. Interrupts counts successfully cancelled activations.

Hover a control or use keyboard focus to inspect it. Hold **Alt** to lock the preview and reveal glossary details. Click **Pin**, press **Alt+P** or drag the card to keep a snapshot. Pinned cards keep their values while you change attributes or switch heroes. Drag them to compare effects. **Esc** dismisses the top card before cancelling aim or opening the menu. Pins survive consecutive encounters and clear on screen changes, including camp.

In Party setup, click **Auto** beside a priority to reserve it for **Manual** use. Reservations follow a skill when reordered or transferred. Unequipping removes the reservation. In battle, click a hero to open their skills or press F1–F3 to select a hero in formation order. Click a ready skill or press its number key, then click the target’s sprite or nameplate. Brace and Sweep need no target click. Press Esc to close the skill menu or cancel aiming. The Clear queue button in the skill menu removes only the selected hero’s pending order. Space pauses combat while you issue commands. Orders start on an available simulation tick after play resumes.

The practice route runs Hollow Crossing, Bombardier & escorts, Burrower swarm and Shield Wall in order. **Start at** selects the first fight. The route cycles through all four groups until its final encounter. **Quick start** uses the saved party and starting encounter. A victory shows a short recap, then the party walks forward while the next enemies enter. The prototype uses 1.5 seconds for the recap and 3 seconds for travel at normal speed. Defeat ends the route. Press R to restart from the chosen first fight.

Formation, skills, manual reservations, selected hero and playback speed persist between encounters. Ordinary transitions preserve resources and cooldowns, with the level and camp rules above. New enemies start fresh. Party effects retain their remaining duration, strength and stack order. Focus, orders and metrics reset. The configured opening focus applies only to the first encounter. During the walk, choose a new focus or queue skills for the incoming fight. Space pauses the recap or walk. Neither counts toward combat time.

In group fights, set Opening focus before starting to direct the first Mark. Click a living enemy or its HUD row to change focus. Click the same target again or use the × in the header to clear it. Restart restores the opening order. The focus outline and Mark diamond are independent. A red countdown appears above the caster and each threatened hero.

These values describe the source encounters before adventure scaling. Adventure enemy HP increases by 5% of base per level above 1. Enemy damage grows 10% of base per level above 1, multiplied by 0.48 through level 3, rising linearly to 0.65 at level 7 and staying at 0.65 thereafter. The lower opening damage lets a starting party reach camp without spending points. Revisit these coefficients after playtesting.

| Encounter | Threat | Preparation |
| --- | --- | --- |
| Bombardier & escorts | Two 115 HP escorts attack for 9 each. The 245 HP Bombardier attacks for 19 and opens with a 4 s Barrage for 48 to each living rear hero. Interrupting starts its 9 s cooldown. | Focus the Bombardier to concentrate Mark and Execute. Disrupting Shot can find a charging enemy even when the party is focused elsewhere. |
| Burrower swarm | Three 105 HP Burrowers bite the first living hero for 9 each. Toxic Bite has a 1.3 s wind-up and an 8 s cooldown. Each bite adds an independent stack of Poison for 10 damage per second over 5 s. | Try the Warrior’s Sweep for 24 damage to every living enemy and Brace for Guard against the next direct hit, blocking up to 12. Move Purify higher to clear stacks sooner. |
| Shield Wall | Nine guards with 36 HP each strike for 3 every 1.8 seconds. Front, middle and back ranks each contain three guards. | Use Sweep to weaken all nine. Select a guard on the field or in the matching three-by-three panel to focus attacks. |

The practice menu offers party setup and a route with the saved configuration. In Hollow Crossing, the default formation places a Warrior in front with a Ranger and Cleric in the rear against the Hollow Warden. The Ranger marks the enemy and interrupts its charged attack. The Warrior builds adrenaline with basic attacks and spends it on Execute. Compare the first two Executes in the log to see the effect of consuming Mark. Restart clears both sides’ resources, statuses, actions and logs according to the route resource rules.

The Cleric uses three support skills in this default priority order. These values are practice tuning.

| Skill | Automatic target and effect | Energy | Cast | Cooldown |
| --- | --- | ---: | ---: | ---: |
| Heal | Restore up to 30 HP to the living ally with the lowest health percentage at or below 90%, including the Cleric. | 9 | 0.65 s | 3 s |
| Purify | Remove up to two newest ailment stacks from the afflicted ally with the lowest health percentage. Skip clean allies before paying. | 6 | 0.35 s | 4 s |
| Aegis | Protect the first living ally in formation for 6 seconds. Block up to 6 damage per direct hit. | 10 | 0.55 s | 9 s |

Each support spell has a 0.3-second aftercast. Formation order breaks ties. The Cleric falls back to a basic attack. The Warden’s practice attack, Venom Strike, has an 8 s cooldown, deals 16 direct damage and adds a Poison stack that deals 10 damage each second for 5 seconds. Each stack expires separately and bypasses Aegis. Poison is the only removable ailment in this example.

The practice editor lets players reorder all three heroes and order up to five skills per hero. It offers one copy per skill. Mark, Keen Strike, Quick Strike and Heavy Blow are shared. The remaining skills use the practice requirements below. These restrictions and tuning values are specific to the practice example. The full loadout editor, progression and full encounters remain goals for the first playable. See [code architecture](CODE_ARCHITECTURE.md) for the implementation boundaries.

### Skill Codex in practice

The main menu opens a read-only collection covering all six professions and Shared. Fresh profiles start with Execute, Disrupting Shot, Heal, Rally, Fireball, Silence and Mark. Practice lets players equip every skill. Undiscovered entries show their full effects and tell players how to discover them. The first successful automatic or manual use permanently records the skill, even if the party loses. Enemy use, queued orders, cancellations, interruptions and viewing an entry do not grant discovery.

Select a skill or pin its preview to clear its New marker. Use profession and discovery filters together with search, interaction, activation type and weapon requirements. The details show untuned values and related skills that interact with the same status. Shared weapon skills show how activation time depends on the weapon.

Existing saves receive one-time credit for equipped skills from the saved party and active adventure. Historical usage was not recorded. Permanent discoveries and unread markers live in a separate profile and survive resetting the party or restarting a route.

### Primary and secondary professions in practice

Select any hero in Party setup and choose a primary before departure. Warrior, Ranger and Cleric remain the default party. Duplicate primaries share the same pool of skill copies and use numbered names. Each hero keeps a stable identity through formation changes and saves. Primaries lock for the route, including camps.

Changing a primary updates the hero’s appearance, base stats and default weapon. A matching secondary clears. The hero keeps ranks in available attributes and gets a refund for the rest. Eligible skills keep their order and manual reservations. Ineligible skills return to the pool. Free starter copies fill remaining slots in priority order without taking another hero’s skills. For example, switching a Ranger to Sorcerer keeps Mark ahead of the Sorcerer starters.

| New primary | Base HP / energy | Default weapon | Starter priority |
| --- | --- | --- | --- |
| Paladin | 175 / 55 | Two-handed hammer | Hammerfall against a caster, Rally when an ally is at or below 85% HP, Sacred Ward on the front ally |
| Sorcerer | 110 / 80 | Staff | Arcane Barrier when an ally is at or below 80% HP, Fireball, Flame Lance |
| Warlock | 130 / 70 | Wand | Silence against a caster, Withering Hex on an uncursed enemy, Life Drain |

**Practice build suggestion.** With the three new primaries in that order, give Paladin a Warrior secondary and put Brace second. Give Warlock a Cleric secondary and put Heal and Purify first. Remove Mark from Sorcerer to open with area magic. This arrangement cleared the first ten encounters in automated checks at starting levels 1, 10 and 20 with attribute investment.

Practice starts with secondary professions unlocked. Select a hero in Party setup and choose any profession other than their primary, or None. Multiple heroes can choose the same secondary. Each hero keeps their primary stats and character model. The equipped weapon appears in the formation preview and battle. A secondary grants access to skills in the shared pool. Equipping a skill already held by another hero moves the single copy.

| Profession | Practice attributes | Available with either profession slot | Additional weapon requirement |
| --- | --- | --- | --- |
| Warrior | Strength, Tactics | Brace, Sweep, Execute | Sweep and Execute require a two-handed sword |
| Cleric | Devotion, Protection | Heal, Purify, Aegis | None |
| Ranger | Marksmanship, Wilderness Survival | Venom Dart, Disrupting Shot | Disrupting Shot requires a bow |
| Paladin | Valor, Inspiration | Hammerfall deals 24 damage and interrupts. Rally heals all living allies for 18 HP. Sacred Ward reduces each direct hit by 4 for 5s. | Hammerfall requires a two-handed hammer |
| Sorcerer | Fire Mastery, Channeling | Arcane Barrier reduces each direct hit by 3 for 4s on all allies. Fireball deals 25 damage to every enemy. Flame Lance deals 32 to one. | Flame Lance requires a staff |
| Warlock | Hexes, Disruption | Silence interrupts and deals 14 damage. Withering Hex deals 5 per second for 5s and refreshes on reapplication. Life Drain deals 24 and heals the caster for half the actual damage, rounded to the nearest HP. | None |

Choose a weapon beside the secondary profession in Party setup. Switching returns incompatible skills to the pool and clears their manual reservations. Compatible skills retain their order and reservations. Removing or replacing the profession that supplied the equipped weapon restores the primary weapon. Weapon selection stays fixed through the route. For example, a Warrior/Ranger can use Disrupting Shot with a bow or Execute and Sweep with a sword.

Basic attacks deal 100% of equipped weapon damage at every level. The two-handed hammer has the strongest hit and the two-handed sword has the highest sustained basic DPS.

| Weapon | Damage | Basic DPS |
| --- | ---: | ---: |
| Two-handed sword | 10 | 6.25 |
| Two-handed hammer | 11 | 6.11 |
| Bow | 8 | 6.15 |
| Staff | 8 | 5.33 |
| Wand | 7 | 5.60 |
| Scepter | 6 | 4.44 |

Execute deals 312% plus 360% against Mark, Sweep 288%, Hammerfall 264%, Keen Strike 240% plus 276% against Mark, Quick Strike 204%, Heavy Blow 624%, and Replenishing Strike and Lacerate 240% each. Apply the attribute multiplier for each component before rounding its damage. Disrupting Shot remains an interrupt with no hit.

Practice attack times are 1.60 s for a two-handed sword, 1.30 s for a bow, 1.35 s for a scepter, 1.80 s for a two-handed hammer, 1.50 s for a staff and 1.25 s for a wand. Weapon speed affects basic attacks and weapon skills. Cast times and attribute ranks stay unchanged.

Venom Dart deals 12 damage and applies Poison for 10 damage per second over 5 seconds. A Warrior with Sorcerer can equip both Execute and Fireball. A Cleric with Warrior can use Brace while keeping the scepter.

Initial skill tuning adds 10% of the base magnitude per effective rank, rounding the final value once. Authored timing bonuses reduce the indicated cast time or cooldown by 1.5% per rank up to 30%. Costs and aftercast remain unchanged. Quick Strike uses equal weights for Strength and Marksmanship. Refunds are free. Changing secondary refunds the outgoing ranks and returns incompatible skills to the pool, clearing their manual reservations. Primary ranks and compatible loadout entries stay in place.

These are prototype settings for practice. The permanent unlock event, run restrictions, attribute curves and final skill requirements remain open.

## First playable in Godot

1. **Prove the decisions.** Build a graybox skill-bar editor with priorities and manual-only settings, a deterministic real-time simulator, one starter party, the two encounters above, and an event log. Verify that transferring an active skill or passive copy frees its old slot and that two eligible units can equip the same skill when they have two copies. Test a queued timed skill, an instant skill during aftercast, and an interrupt that retains spent resources. Verify that focus redirects eligible attacks while healing and protection still work, and that the AI follows authored conditions and skips reserved skills.
2. **Prove the loop.** Build single-unit run setup and a short tutorial route that adds recruits at milestones before the three-member test encounters. Start the player with active skills. Verify that Warrior, Cleric, and Ranger can each beat the same first boss using their starting skill options. After the first boss, verify that each starting profession receives its one introductory passive and that the player can explain what it changes in their existing loadout. Try an offer of up to three fixed-profession candidates and see whether the player can explain how their pick fits the party. Verify that offers stop once all three slots are filled. Use a test profile with secondary professions already unlocked to try one hybrid skill. Let the player use free reallocation to compare deeper investment in one attribute with spreading the same budget across two. Verify that a newly found active skill appears among eligible starting choices on a new run, that the five-skill starting limit applies, and that the secondary profession unlock persists.
3. **Prove the presentation.** Put the expedition on one 2.5D arena with placeholder sprites, then add a readable set of attack, impact, status, and defeat animations. Check that animation movement leaves combat targeting and outcomes consistent. Test the camera with the largest enemy group at normal and accelerated playback.

The first playable succeeds when a tester can identify a threat during scouting, explain how two party members will work together, and improve the result by swapping a skill or changing formation. A prepared party should be able to win on autopilot. A manual override should let the tester act on a specific opportunity and see its effect in the recap.

## Open design decisions

- What does the first tutorial boss's signature skill do when it resolves, and how often does the boss use it?
- How often do players specialize or spread their points at camps?
- What event permanently unlocks secondary professions? How do additional units gain secondary professions, and can that choice change during a run?
- Which profession or attribute requirements grant access to individual skills, and which powerful spells require a staff or wand?
- What attributes, active skills, and passives define each profession's builds?
- Which skills are available on a fresh profile, and which prior unlocks qualify for a trainer discount?
- What setting and progression structure best support the party-building loop once the short expedition is fun?
