# A map with paths, enemy armies, mini bosses and big bosses

Status: approved by the owner on 2026-12-30. The first part, battles against armies, is built, and its balance is not finished (see README).
The map, mini bosses and big bosses are not built yet. Plan of the first part: `docs/superpowers/plans/2026-12-30-army-battles.md`

## What we want, and why

The owner asked for this:

- A map with more paths
- A normal place on the map is a fight against an enemy army
- An elite place is a fight against a mini boss
- At the end stands a big boss
- The climb has 4 levels, and level 4 is the hardest. Each level has 5 to 8 stages

Our reading of the reason (not said by the owner): the choice of a path should matter, and giants should feel special. Today every fight is against a giant.

Points marked **(call)** are choices we made. The owner can change each of them.

## Goals

- Before the first step the player can see all of a level and plan a way through it
- Three kinds of fights that feel different: army, mini boss, big boss
- Each level is harder than the one before
- A battle between two armies is worth playing alone: formations, flanks, charges and courage decide it

## Not part of this

- The giants, terrain and boulders of milestone 3. This work comes before it **(call)**
- Shops, events and money on the map
- War machines and heroes in enemy armies
- A fight against an army and a giant at the same time
- New bodies or new attacks for giants
- Choosing how hard the climb is

It would be a failure if army battles were only a delay before the next giant, or if they were won by sending everybody forward at once.

## The map

### Shape

| Level | Land | Stages | Big boss at the end |
|---|---|---|---|
| 1 | Meadow | 5 | The Ashroot |
| 2 | Dunes | 6 | The Bastion |
| 3 | Snow | 7 | The Orrery |
| 4 | Ash (new) | 8 | The Umberdial |

- The number of stages is fixed for each level, so a higher level is also longer **(call)**. The big boss is the last stage and is counted. That makes 26 stages in a climb
- Each stage before the boss has 2 to 4 places. Lines join a place to one, two or three places of the next stage. Lines never cross
- The player starts at any place of stage 1, and then can only follow the lines. Every place can be reached, and every place leads to the boss
- The four levels are four maps, one after the other. The next one appears when the big boss has fallen

An example for level 1. `A` army, `E` elite, `C` camp:

```
stage 5            [ BIG BOSS ]
                  /      |      \
stage 4         C        C        C
                | \    /   \    / |
stage 3         A    E       A    E
                |  /   \   /   \  |
stage 2         E        A        A
                |  \   /   \   /  |
stage 1         A        A        A
```

### What stands where **(call)**

- Stage 1 of each level has only armies
- The stage before the big boss has only camps, so nobody meets a big boss without a rest
- The stages between have armies and elites. Levels 3 and 4 also have one camp there
- Each level has at least two elites
- An elite is never the only way on: from every place the player can go to something else
- All chance comes from the seed of the climb, as today. The same number gives the same maps

### What the player sees

- The signs of all places of the level, and the lines between them. An army has crossed swords, an elite has the sign of its giant, a camp has a tent
- The places the player can go to now are bright. The way already taken is marked, and places that cannot be reached any more are faint
- The list on the right has one row for each place that can be reached now, as today: who waits there, a hint, and the reward. An army row lists its regiments. The number keys and the mouse work as today
- The top line shows `Level 2 / 4` and `Stage 3 / 6`
- Each level has its own background in the colours of its land. The picture with six islands is replaced

## Kinds of places

| Place | Fight | Reward |
|---|---|---|
| Army | Enemy regiments | 1 |
| Elite | A mini boss with 1 trait, 2 on level 4 | 2 |
| Camp | None | None. 80% of the fallen come back, as today |
| Big boss | A big boss | 2, and its trophy is offered if it has one. 80% of the fallen come back. After the Umberdial the climb is won |

- **Mini bosses** are the Cairn, the Dolmen, the Menhir and the Riftmaw, with less health than today. A fight should take 1.5 to 2.5 minutes. They keep their size and attacks
- **Big bosses** never appear anywhere else. They have more health than a mini boss of the same level. A fight should take 3 to 5 minutes
- Giants that were not met yet come first, as today
- After a won army or elite fight 30% of the fallen come back, and every regiment gains experience, as today
- A longer climb gives more rewards and experience. The limits for both (`most` of a boon, `most_experience`) were made for six fights and must be checked again. When fewer than three things are left to offer, reinforcements fill the list, so there is always something to take

## Battles between two armies

### What the player meets

- Three enemy regiments at the start of level 1, up to eight at the end of level 4
- Spears, swords, bows and riders. Heavy hammers from level 3 on
- Six armies, each with a name, a hint and a mix of regiments, for example many riders, or a wall of spears with bows behind it. Each has a first level, as giants do now
- The enemy stands in the north, as the giant does. The player places the army first, as today
- All enemies wear one dark colour that no regiment of the player wears. Their flags are red

### Rules

- **Attack**: click an enemy regiment or its ring, as with a part of a giant. The preview, the arrows and the formations work the same way
- **Melee**: soldiers near enough to the enemy regiment strike, and the harm falls on the nearest enemies. A regiment that is attacked by hand strikes back, also without an order
- **Arrows and machines**: the harm falls on soldiers of the target. Missiles that go astray and lines of fire hurt friends, as today. A regiment without an order shoots at the nearest enemy in reach
- **Side and rear**: armour counts half there and losses frighten more. These rules exist in `data/rules.tres`
- **Charge**: the bonus after a run counts against soldiers, too. A braced regiment that is charged from the front gives harm back
- **Spears**: the bonus against large foes counts against riders, not against men on foot
- **Courage and stamina**: the same rules for both sides. Enemies waver, run and come back. There is no terror from a giant
- **End**: the battle is won when no enemy regiment obeys any more, and lost when none of the player does
- **Resolve**: an enemy regiment that breaks gives resolve and heart, as a part of a giant does

### Commands of the heroes

Commands for the own army work as they are. Commands that work on the giant work on one enemy regiment: the one that the chosen regiments attack, or else the one
nearest to the hero. The hero must be as close to it as to a giant.

| Effect | On an enemy regiment |
|---|---|
| Holds | It cannot move |
| Blinds | It does not shoot, and does not start a new attack |
| Slows | It moves, strikes and shoots at half speed |
| Exposes | Harm to it counts more |
| Strikes | The star or the lance lands in the middle of it and hurts everybody in a circle |

The texts of these commands must fit both kinds of battle.

### The enemy commander

- It uses the same orders as the player (`Commander.order_*`), and only `Battle.tick()` moves it
- Spears and swords advance as a line. Bows stay behind them and shoot. Riders go around the side to bows, machines or a regiment that is already in a fight. Spears turn to riders that come near
- It decides about once a second, so the player can surprise it
- It always advances, so a battle cannot stand still. A fight should take 1.5 to 3 minutes

## How hard it is

- Each level has its own numbers for the health and harm of giants and for the size and skill of armies. Within a level they rise a little from stage to stage
- Traits stay with giants. Armies have none **(call)**
- Aims for the simulated players, with 20 climbs for each hero:
  - STEADY wins most climbs. SLOW wins about a third, and most of its climbs reach level 3
  - No hero wins twice as often as another
  - Fewer SLOW climbs survive each level than the level before
  - Against an army, STEADY wins most battles, and RUSH and PASSIVE lose most
- A full climb is 26 stages, 4 or more of them camps. With the times above that is about 45 to 70 minutes. This is a guess until army battles exist. The game saves after each step, as today

## Limits we accept

- Soldiers can still walk through each other. Two regiments in melee stop front to front, but single men can overlap
- A climb that was saved before this change cannot go on. The number of wins stays. The best level is counted anew, because level 4 now means something else

## Approaches

**How two armies fight**

1. **Two real armies (chosen).** The enemy uses the same regiments, courage, formations and orders as the player. This needs the most change in the rules of a
   regiment, because today it can only aim at a giant. All later work on regiments then helps both sides
2. **An enemy army disguised as a giant,** with each regiment as one of its parts. Quicker to build, but the enemy would have no courage, flanks or charges. It would
   feel like another giant, and that is what we want to leave behind
3. **A separate, simpler battle for armies.** The battle against giants would stay untouched, but there would be two sets of rules to keep even

**How the map is made**

1. **Drawn from the seed by rules (chosen).** Each climb is different, and tests can check the rules on hundreds of maps
2. **Maps made by hand.** Better control, but a player knows them after a few climbs

The owner described what the game should do and left how to build it to us, so these are our choices.

## For the builder

- **Order**: first the army battle with a file of its own in `data/battles/`, tuned and tested alone. Then the map and the four levels. Then the balance of whole climbs. Each part ends with all tests passing
- `Battle.regiments` should keep meaning the army of the player, because `RunState.after_battle()`, the HUD and the commands rely on it. The enemy gets a list of its own
- A target is now a part of a giant or a regiment. Both should answer the same questions (where it stands, whether it can be reached, take harm), so orders do not need two paths
- `BattleDef.boss` may be empty. `battle.boss` is used in `battle/`, `command/`, `effects/`, `regiments/`, `ui/` and `tests/captain.gd`
- Numbers belong in `data/`. `RunDef` gets one entry for each level: name, land, stages, big boss, mini bosses, armies and strength. This replaces `health`, `damage`, `lands`, `names`, `camp_levels`, `affix_from` and `final_boss`. An enemy army is a new kind of file, and enemy regiments are `RegimentDef` files
- `first_level` of giants and `pips` count levels from 1 to 4 now
- Today `level` in `RunState` means one step. It becomes a level and a stage, and the save needs both, the way taken, and a version
- The ash land is a new `art/ramps_ash.png`. `tools/make_art.mjs` needs a folder from another repository, so a small tool makes it from the snow colours. The land tests must cover it
- `tools/paint_spire.mjs` paints the four backgrounds. The places are drawn by the game, because they change with the seed
- Search the web before using a name for an enemy army
- `Captain` needs a way to play against an army. A script beside `tests/duel.gd` tries one army alone
- New tests: rules of the map on many seeds; both sides lose men in melee; harm from the side counts more; spears beat riders, and riders beat bows; an army battle always ends; each command that worked on a giant works on a regiment; save and load in the middle of a level
- Update `README.md`, `ARCHITECTURE.md`, `AGENTS.md` and the pictures in `docs/`
- Work on a branch and open a pull request. Pull requests 3, 4 and 5 are open and build on each other, so this one starts from `claude/umberdial`
