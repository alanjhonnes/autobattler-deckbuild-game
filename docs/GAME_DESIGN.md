# Party Autobattler

Game design document · v0.33 · Prototype draft

## Game overview

Create one starting unit, then build a party of up to three units whose skills complement each other in real-time battles. Build around each member's professions, attributes, active skills, and optional build-defining passive. Set the order in which the AI considers skills and reserve any skills you want to activate yourself. During combat, you can command any party member to use an equipped active skill as soon as they are free to act. After each fight, you can revise the build or continue with your current setup.

The core is a multi-member party autobattler against enemies, presented on a 2.5D stage with the party on the left and enemies on the right. The systems, counts, and names below are working proposals for the first playable version.

## Design pillars

- **Build the party as a team.** One member can set up another member's attack, buy time for a slow skill, or cover a weakness in an ally's loadout.
- **Let the encounter define a good build.** A strong party has a clear win condition and enough protection, recovery, or disruption to make it work. Different enemies should reward different tradeoffs.
- **Make results explainable.** The player should be able to predict their opening plan and see which action, missed opportunity, or enemy threat decided the fight.

## Core loop

At the start of a new run, the player assembles a single starting unit. Choose its primary profession, a secondary profession if the system is unlocked, and up to five eligible active skills. The passive slot starts empty. The five-skill limit applies to starting selection. The unit can equip up to eight active skills as its options expand during the run.

1. **Scout.** Preview the enemy lineup and signature attacks. Show who an attack can hit and how to recognize its wind-up.
2. **Prepare.** Review the formation, skill bars, build-defining passives, automatic skill priorities, and attribute ranks. Reallocate attribute points freely, adjust the build, or start the next fight with the current setup.
3. **Fight.** Both sides act automatically in real time. The player can call a party-wide focus target or activate a skill from any party member's bar. Skill loadouts are locked during the fight.
4. **Review.** Show the result, remaining health, and a short event log. Highlight events that explain the outcome, such as a bonus attack that triggered or a charged attack that went uninterrupted.
5. **Continue or rebuild.** Recruit party members after boss victories or major milestones while the party has fewer than three units. Return to preparation whenever there is another fight. In the proposed expedition, victory advances the party and defeat ends the expedition. Prototype practice mode lets players adjust and retry either test encounter after a win or loss.

## Professions, attributes, and skill bars

Each unit can equip **up to eight active skills and one build-defining passive** in a separate slot. The active bar holds reusable abilities that the AI can use or the player can activate directly. The passive takes effect automatically according to its own rules. *Guild Wars* is the reference for selecting and activating skills from a limited bar. [Guild Wars skill-bar reference](https://wiki.guildwars.com/wiki/Skill_bar)

### Professions and skill acquisition

Each character has a fixed primary profession. For the starting unit, the player sets that profession at run creation. Completing a meta-progression event permanently enables the secondary profession system for new runs. A unit's secondary profession expands its attributes and skill options. Which combinations are allowed, how additional units gain secondary professions, and whether a secondary profession can change during a run are open.

The initial roster has six professions. A unit's primary profession determines its weapon type. With three units and both profession slots available to each, a party can cover all six by choosing a different profession for each primary and secondary slot.

| Primary profession | Weapon type | Combat focus |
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

### Attribute points and ranks

Each unit receives a fixed allotment of attribute points per level. The player freely distributes that unit's points across attributes from its primary and, once selected, secondary profession. Both professions draw from the same unit-level point budget. Between fights, players can refund and reallocate any of that unit's spent attribute points for free, using the rank costs of the new allocation.

Raising an attribute by one rank costs more at higher ranks. As the price of the next rank rises, the player can choose between deepening a specialty and buying several lower ranks in other attributes. This encourages varied and hybrid builds. Show the unit's unspent points and the next rank's cost in the editor. The points granted per level and the rank cost curve are open.

### Attribute scaling

Each skill is associated with one or more attributes. Individual skill parameters can scale independently, so investment in a hybrid skill can improve different parts of the same action. For example, **Fire Sword** could scale as follows.

| Skill parameter | Scaling attributes |
| --- | --- |
| Direct hit damage | Sword Mastery and Fire Mastery |
| Burning damage per tick | Fire Mastery |

Sword Mastery would increase the direct hit. Fire Mastery would improve both the hit and the burn. The exact scaling curves are open. In preparation, show each parameter's governing attributes and its current value so players can see what an investment would improve.

### Build-defining passive

The tutorial begins with a few battles fought using active skills. Defeating its first boss awards one predetermined introductory passive for the starting unit's chosen primary profession. When handing it out, explain what the passive changes and which equipped skills can benefit from it. The timing of passive acquisition in subsequent runs can vary with their rewards and trainers.

The Ranger's introductory passive grants `+1 maxStanceCount`. Hunter's Fury and Natural Stride are available in the Ranger's starting active skill pool. Before the boss, players who choose both can switch between them. After equipping the passive, they can keep both active at once.

| Ranger starting stance | Effect while active |
| --- | --- |
| Hunter's Fury | Increases attack speed by 33% |
| Natural Stride | Grants a 50% chance to dodge any incoming hit |

Natural Stride applies to every effect resolved as a hit against the unit, including weapon, spell, and area hits. A dodged hit deals zero damage and prevents all on-hit effects. For example, a dodged weapon hit that would apply Poison leaves the target's Poison stacks unchanged.

Tune the duration, cooldown, and resource cost of both starting stances in the playable prototype, including how much of a fight the Ranger can spend with both stances active after earning the introductory passive.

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

Skills specify their effects, legal targets, activation timing, cooldown, and any resource costs or other requirements. Start with three reusable effects. **Mark** lasts until consumed or combat ends. It is limited to one per target, and each resolved Mark combo consumes it. **Guard** reduces the next damaging hit and then expires. **Interrupt** cancels an active charge. Execute deals bonus damage to a marked target and base damage otherwise.

### Ailments, curses, and stances

- **Ailments** are common harmful effects that can stack. Each stack has its own duration and expires independently. For example, applying Poison again adds a new stack with its own timer while existing stacks keep their timers. Each ailment cleanse specifies how many stacks it removes. It removes eligible stacks in reverse order of application, starting with the newest.
- **Curses** are distinct, individually defined harmful effects that are generally stronger than ailments. Reapplying the same curse refreshes its duration without adding a stack unless the curse explicitly defines a different rule. Ailment removal and curse removal target their respective categories. A skill can explicitly remove effects from both categories.
- **Stances** are limited by a unit's `maxStanceCount`, which defaults to `1`. Activating a stance at capacity replaces the oldest active stance, based on activation order. If capacity drops, remove active stances from oldest to newest until the unit is within its new limit. The Ranger's introductory passive adds `+1` to `maxStanceCount`, allowing two concurrent stances at the base value. Other skills can modify the same stat.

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

## Skill activation and resources

Use the real-time action lifecycle and skill resource model from `skill-node-roguelike-rpg`. [Reference combat design](../../skill-node-roguelike-rpg/docs/GAME_DESIGN.md)

- **Activation.** Cast skills use an authored wind-up affected by cast speed. Weapon skills use the weapon's attack time, adjusted by the skill and attack speed. Instant skills resolve as soon as activation is accepted. Each combatant can perform one activation at a time.
- **Aftercast and cooldown.** When a skill resolves, apply its effects and start its own cooldown. A skill can also impose an aftercast delay on its user. Timed actions wait for aftercast to finish, while eligible instant skills can execute during aftercast. Interrupts apply to an active wind-up.
- **Energy and adrenaline.** Each member has a capped energy pool that regenerates over time and a capped adrenaline pool that builds by one per completed damaging weapon action. Skills can cost energy, adrenaline, both, or neither. Check affordability and pay all costs when activation begins. Queuing or rejecting a command spends nothing. An interrupted skill keeps its committed costs and starts its cooldown.
- **Encounter reset.** For the prototype, begin each battle with full health and energy, zero adrenaline, and skills off cooldown. Tune resource caps, regeneration, and timing against the test encounters.

## Automatic combat, focus orders, and manual overrides

Combat runs continuously. Each combatant acts independently when free to act. Each party member's equipped skills have a player-set priority and can be reserved for manual use. Manual commands take precedence over that member's automatic choices.

- **Default AI.** Use authored behavior profiles based on the reference game's rules and target selectors. A rule selects suitable targets and checks conditions such as missing health, an active cast, or an existing status. For example, a heal prefers the ally with the lowest health percentage, and an interrupt looks for an enemy actively using a skill. The AI chooses the highest-priority eligible equipped skill and falls back to a basic attack. Players adjust priorities and reserve skills for manual use. Default profiles handle conditions and targeting. [Reference AI evaluator](../../skill-node-roguelike-rpg/scripts/systems/ai/ai_rule_evaluator.gd)
- **Party focus.** The player can designate a living enemy for the party to prioritize during combat. Each member continues to choose skills using their own priorities and default AI rules.
- **Prototype focus behavior.** For each new automatic enemy-targeted action, prefer the focused enemy if it meets the skill's targeting rules and AI conditions. Otherwise, use the usual target selection. Ally-targeted skills, active casts, and explicit targets on manual commands follow their normal rules. The focus order lasts until replaced, cleared by the player, or the target is defeated.
- **Manual activation.** Choose any party member, a ready skill, and a target where needed. The command takes priority over the member's next AI choice and starts as soon as the member can use it. Manual commands share the same casting, cooldown, cost, and legal-target rules as AI activations. An authored AI condition guides automated choices, such as when to heal. The player can use the heal manually whenever its activation requirements are met.
- **Prototype queue behavior.** Keep one pending command per member. A new valid command replaces their pending command. Wait for the current activation to end and, for a timed skill, for any aftercast. Recheck costs, cooldown, and target when the command can start. If it has become invalid, show why, clear it, and resume automation. Automation also resumes after a successful command.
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

- **Stage and camera.** Start with a 3D arena, pixel-art character sprites, and a slightly elevated three-quarter camera. The party faces right and enemies face left. Keep both sides in frame and stagger their positions in depth so silhouettes and health bars stay distinct. Reserve camera movement for major beats where it preserves action readability.
- **First arena.** Prototype a flooded waystation with shallow reflections, warm lanterns around the party, cool light behind the enemies, and a clear central space for attacks. Keep foreground props out of combat silhouettes.
- **Combat readability.** Show the acting unit, its target, health changes, and key status effects. Give the party's focus order a distinct indicator so it can be read alongside the Mark status and individual skill targets. Telegraph charged attacks on both the enemy and the intended targets. Pair color with icons and motion cues.
- **Screen flow.** Use the arena for scouting and formation setup. Show professions, attributes, passive, active skills, priorities, and manual-only settings in the loadout editor. During combat, let the player switch between party members' skill bars quickly. Show energy, adrenaline, cooldowns, current activation or aftercast, and any pending command. After the recap, let the player proceed with the current build or return to the editor.

## First playable in Godot

1. **Prove the decisions.** Build a graybox skill-bar editor with priorities and manual-only settings, a deterministic real-time simulator, one starter party, the two encounters above, and an event log. Verify that transferring an active skill or passive copy frees its old slot and that two eligible units can equip the same skill when they have two copies. Test a queued timed skill, an instant skill during aftercast, and an interrupt that retains spent resources. Verify that focus redirects eligible attacks while healing and protection still work, and that the AI follows authored conditions and skips reserved skills.
2. **Prove the loop.** Build single-unit run setup and a short tutorial route that adds recruits at milestones before the three-member test encounters. Start the player with active skills. Verify that Warrior, Cleric, and Ranger can each beat the same first boss using their starting skill options. After the first boss, verify that each starting profession receives its one introductory passive and that the player can explain what it changes in their existing loadout. Try an offer of up to three fixed-profession candidates and see whether the player can explain how their pick fits the party. Verify that offers stop once all three slots are filled. Use a test profile with secondary professions already unlocked to try one hybrid skill. Let the player use free reallocation to compare deeper investment in one attribute with spreading the same budget across two. Verify that a newly found active skill appears among eligible starting choices on a new run, that the five-skill starting limit applies, and that the secondary profession unlock persists.
3. **Prove the presentation.** Put the expedition on one 2.5D arena with placeholder sprites, then add a readable set of attack, impact, status, and defeat animations. Check that animation movement leaves combat targeting and outcomes consistent. Test the camera with the largest enemy group at normal and accelerated playback.

The first playable succeeds when a tester can identify a threat during scouting, explain how two party members will work together, and improve the result by swapping a skill or changing formation. A prepared party should be able to win on autopilot. A manual override should let the tester act on a specific opportunity and see its effect in the recap.

## Open design decisions

- What does the first tutorial boss's signature skill do when it resolves, and how often does the boss use it?
- What point grant and rank cost curve create the intended tradeoff between specializing and spreading points?
- What event permanently unlocks secondary professions? How do additional units gain secondary professions, and can that choice change during a run?
- Which profession or attribute requirements grant access to individual skills, and which powerful spells require a staff or wand?
- What attributes, active skills, and passives define each profession's builds?
- Which skills are available on a fresh profile, and which prior unlocks qualify for a trainer discount?
- Should health carry between encounters to give defensive and recovery skills expedition value?
- What setting and progression structure best support the party-building loop once the short expedition is fun?
