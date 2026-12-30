# Dusk

A roguelike of regiments against stone giants, in Godot 4.7. You command formations, not single soldiers. Climb six levels with one army.
The final boss waits at the top.

![Choosing the way up, level by level](docs/climb.jpg)

The inside is explained in [ARCHITECTURE.md](ARCHITECTURE.md).

## Start

Import `project.godot` in Godot 4.7 or newer and press F5. It uses the Forward+ renderer, so it needs a computer with Vulkan,
Direct3D 12 or Metal. It does not run in a browser or on a phone.

## Six heroes

![Choosing who leads](docs/factions.jpg)

Every climb and every single battle begins with this choice. The hero stands on the field with a guard, and only the hero gives commands.

| Hero | People | Commands (`R` `T` `F` `G`) | Their own regiment | Gift |
|---|---|---|---|---|
| **Brannoc**, the Forgemaster | Ironhold: armour and siege | Everybody shoots now. Stone skin. **Chains that hold a giant, even a flying one.** Repairs | Hammerers go through armour | More armour for all |
| **Sarnai**, the Sunchaser | The Long Riders: speed and the first blow | The army moves half as fast again. Rally. Fresh horses. Stronger charges | Bow riders shoot on the move | Everybody tires more slowly |
| **Maelis**, the Grovekeeper | The Rootbound: courage and patience | Rally from afar. **The fallen get up.** Blows come back threefold. Mist that blinds the giant | Thorn wardens hold the line | More leadership, more of the fallen return |
| **Caelum**, the Nightreader | The Star Wardens: precision and time | **A falling star.** A dome of glass. Time slows for the giant. Its weakness shows | Star callers burn through armour | Longer reach, fewer strays |
| **Iora**, the Sun Knight | Dawn Choir | Rally nearby troops. Shield them. Call down a sun lance. Strengthen attacks and charges | Sun Blades cut through armour | More armour for all |
| **Vesk**, the Thorn King | Briar Court | Move faster. Bind and expose the giant. Reload shooters. Rally and heal nearby troops | Briar Bows shoot from farther away | Faster movement and reloading |

If the hero falls there are no more commands in that battle, and everybody loses heart. After a victory the hero is back, even if the whole guard fell.
Each hero also has two boons that nobody else is offered.

![The chains of Brannoc pull the Orrery down](docs/chains.jpg)

## The climb

1. You start with your hero and four regiments. On each level you choose between two foes. An **elite** is harder and gives two rewards
2. After a victory you take one of three things: a new regiment, reinforcements, or a **boon** that lasts for the whole climb
3. **The dead stay dead.** Three in ten are replaced after each level, and men who ran come back. A regiment without survivors is gone. The others gain experience
4. From level 3 on every foe has a trait, for example Furious or Armoured. On level 4 you may rest in a camp instead
5. On level 6 stands the Umberdial, a walking sundial. Win, and the climb is won. If the army breaks on any level, it is over and you start again with another way up

The game saves after every step. If you close it during a fight, that fight starts again.

New kinds of foes come first, so a climb seldom shows the same one twice.

| Foe | From level | What it does | What helps |
|---|---|---|---|
| Cairn | 1 | Hops, jumps on you, throws stones | Everybody can reach its stones |
| Dolmen | 1 | Charges down a lane, rears up, shakes the ground | A braced spear square, machines against the capstone |
| Menhir | 1 | Beams from afar, pushes everybody away | Loose ranks, break both wards first |
| **Riftmaw** | 2 | Leaps and spits embers at up to two groups | Spread out and break the jaw to stop the spit |
| **Ashroot** | 2 | Lashes an entire lane with roots and pushes nearby troops away | Break the seed pods to stop the lash |
| **Orrery** | 3 | **Flies.** Drops shards in many places, and its wind scatters arrows | Ballistas break the wings. It crashes, and then swords reach it |
| **Bastion** | 3 | **Marches on your camp.** You lose when it arrives | A tenth of the harm from the front, **three times from behind**. Squares in its way slow it down, lancers ride around it |
| **Umberdial** | 6 | Stomp, slam and beam. The final boss | See below |

| ![Riftmaw with its jaw intact](docs/maw.jpg) | ![Ashroot with both seed pods](docs/briar.jpg) |
|---|---|
| Riftmaw opens its jaw before it attacks | Ashroot opens its pods before the roots strike |

The Orrery and the Bastion fight in three phases and leave a trophy that no other foe has.

| ![The Bastion, seen from behind](docs/bastion.jpg) | ![The Orrery drops its shards](docs/orrery.jpg) |
|---|---|
| The kiln of the Bastion is open at the back | The Orrery stays out of reach until its wings break |

## How to play

| | |
|---|---|
| Choose | Click, drag a box, `1` to `9` and `0`, `Ctrl+A` for all. `Shift` adds |
| Control groups | `Ctrl+1` to `Ctrl+9` stores, `1` to `9` calls |
| Form a line | **Right-drag**: the line you draw is the front rank. Dots show every place |
| Move | Right-click. The regiment keeps its width and looks at the boss |
| Attack a part | Click a ring on the boss, or right-click the stone |
| Attack an enemy regiment | Right-click its men, or click the ring over it |
| Formation | `Z` shieldwall, `X` spear square, `C` loose, `V` wedge, `B` firing line. The same key again ends it |
| Commands | `R` `T` `F` `G`: the four commands of your hero. They cost resolve |
| Stop | `H`. A shieldwall or a square braces once it stands still |
| Tactical pause | `Space`. Orders still count |
| Speed | `Tab`: 0.5x, 1x, 2x |
| Camera | `W` `A` `S` `D` or the edge of the window, wheel, `Q` and `E`. Close is low, far is steep |

Before you start the battle, regiments stand at once where you put them.

![The Umberdial raises a foot over three spear squares](docs/umberdial.jpg)

**How to win against the Umberdial**: pin the feet with spear squares. Crack the dial with ballistas and trebuchets, because arrows bounce off. Leave the red
ground before the beam burns it. Whenever a part breaks or the core loses a third, the giant goes down for 5 seconds: send wedges of swords at the core.

![The formations: shieldwall, a braced square, loose ranks, a wedge, and a firing line of archers and ballistas](docs/formations.jpg)

| Formation | Good for | Bad for |
|---|---|---|
| Shieldwall | Blows and beams from the front | Speed, attack |
| Spear square | Standing under stomps and slams. Blows come back to the giant, and enough of them make it stumble | Beams |
| Loose | Half the harm from blows and beams | Melee |
| Wedge | Five seconds at an open core | Long fights: it tires |
| Firing line | Faster shooting | Everything that hits it |

**Courage**: the two bars over each flag are leadership and stamina. Terror near the giant, losses and beams wear leadership down. Below 40 a
regiment wavers, below 15 it runs and does not obey. Your **hero** steadies everybody near, and brings back those who run. A regiment
that reaches the edge of the field is gone. The battle is lost when nobody obeys any more.

**Commands** are paid with resolve. It grows slowly, and jumps when a part of the giant breaks. A ring runs over the ground and shows who is reached.
Those that work on the giant need the hero close enough to it. They also work during the pause, and different ones add up.

**Fatigue**: marching, wedges, hills and melee tire. Tired men are slower, reload slower and protect themselves worse. Send fresh ones.

**Your own missiles hurt you**: ballistas shoot flat and wait while friends stand in front of them. The orange arrows show the ground to keep free, and it
is much longer when the giant is down. Trebuchets shoot over everybody, but a quarter of their stones miss, and they cannot hit anything near them.

**Lancers** are fast and hit hardest in the first moment. Point at a part of the giant to see how much a blow counts from where they stand.

## Battles against armies

![Swords and spears of both sides meet, and dark enemy regiments wait behind them](docs/army.jpg)

Instead of a giant an enemy army can stand on the field. These battles are not part of the climb yet. To play one, open `battle/battle.tscn`, set `Def` of
the node `Battle` to `data/battles/meadow_army.tres` and press F6. Change `enemy` and `enemy_size` in that file for another army or a smaller one.

- **Courage decides.** A regiment that loses many men, is struck from the side or behind, or sees its neighbours run, runs too. Those who run may come back
- **Spears stop riders.** A braced shieldwall or square gives the first blow of a charge back
- **Keep your bows behind a line.** Enemy riders go around your side and look for whoever shoots. When only bows are left, they come and fight by hand
- **Your hero counts twice**: regiments near the hero hold longer, and every enemy regiment that breaks gives resolve
- You win when no enemy regiment obeys any more

| Army | From level | |
|---|---|---|
| The Grey Levy | 1 | A bit of everything. The one in `meadow_army.tres` |
| The Spear Hedge | 1 | A wall of spears with bows behind it |
| The Long Gallop | 2 | Many riders. They look for your bows |
| The Rain Company | 2 | More bows than anybody. Do not wait |
| The Quarry Hammers | 3 | Heavy men who go through shields |
| The Last Muster | 3 | Everybody who can still walk |

## Change it

Every number is in `data/`. Open a `.tres` file in the inspector and press F5.

- **A regiment**: copy a file in `data/regiments/`, then add it to `data/battles/meadow_umberdial.tres`
- **A formation**: `data/formations/`. **Courage, fatigue, charge and brace**: `data/rules.tres`
- **A foe**: `data/bosses/`. The bodies are in `bosses/`, and blocks can be moved in the editor
- **An enemy army**: `data/armies/`. Its regiments are the files `foe_*` in `data/regiments/`
- **A hero**: `data/heroes/`. **The commands**: `data/powers/`
- **The climb**: `data/run/climb.tres` has the levels, health, damage, healing and the first army. Boons and traits are files beside it
- **One battle alone**: open `battle/battle.tscn` and press F6
- **Check the balance** without playing. This prints how 3 battles end:

```sh
godot --headless --path . -s tests/tune.gd -- STEADY 1 3
```

The same for whole climbs:

```sh
godot --headless --path . -s tests/climb.gd -- SLOW 1 3 brannoc
```

A simulated player who looks only every two seconds and never pauses (SLOW) won 56 of 120 climbs: of 20 each, 11 with Brannoc, 5 with Sarnai, 11 with Maelis,
10 with Caelum, 13 with Iora, 6 with Vesk. That is more than the third we aim for, and the heroes are not yet even. One who reacts within half a second (STEADY)
won 120 of 120. `tests/duel.gd` tries one foe alone.

In the single battle against the Umberdial a simulated player who follows the advice above (STEADY) won 6 of 6 battles, in 2.9 to 3.8 minutes. The same player without
formations (LINES) also won 6 of 6, but needed 3.8 to 4.3 minutes. Doing nothing (PASSIVE) lost 6 of 6. Sending everybody at once (RUSH) lost 5 of 6, and the
sixth battle did not end (see Limits). These are simulated players, not people.

`tests/skirmish.gd` tries one enemy army alone: which army, how many of its regiments, recruits of the player, style, first seed, how many battles, hero.

```sh
godot --headless --path . -s tests/skirmish.gd -- grey_levy 5 2 STEADY 1 6 brannoc
```

Measured with every army at 3, 5 and 8 regiments and all six heroes in turn, 96 battles for each style:

| | Won | Seconds | Men lost |
|---|---|---|---|
| STEADY | 78 of 96 | 102 | 43% |
| LINES | 71 of 96 | 99 | 50% |
| RUSH | 57 of 96 | 153 | 72% |
| PASSIVE | 49 of 96 | 146 | 81% |

Every battle ended. Careless players still win too often: RUSH and PASSIVE should lose two of three. The Quarry Hammers and the Last Muster at full size beat
STEADY more often than we want. The heroes are not even here: STEADY won 16 of 16 with Maelis and with Iora, but 7 of 16 with Sarnai.

## Tests

```sh
godot --headless --path . --import
godot --headless --path . -s tests/run.gd
```

The first line is needed once. Add `-- orders` to the second to run only `test_orders.gd`. Tested in Godot 4.7.2 on Linux, with a software driver, and
on Windows.

## Limits

- **Speed on a real graphics card was not measured.** The processor needs 0.5 ms a frame for 3,120 soldiers, the graphics card is unknown
- No sound yet
- Soldiers walk through the feet of the boss and through each other when regiments cross. In a melee the front ranks stop before each other, but single men
  overlap
- Before a battle against an army starts, the panel at the top hides most of the enemy. Move the camera to see them
- Terrain has no effect on the fight yet, except that hills tire: milestone 3
- A giant strikes only where enough soldiers stand. When a few men stand at its feet and the rest of the army is far away, it can follow them without a
  blow, and the battle does not end until you give an order
- Soldiers choose straight ways, so a formation is only in shape when it stands
- The game follows the style of the game [Torea](https://www.tiktok.com/@toreadev), but the names, bodies and parts are our own. A web search in December 2026
  found no other game with the name Umberdial. That was not a trademark check: have one made before you sell the game

## Pictures

`node tools/make_art.mjs <folder of gergasi>` draws the soldiers and copies plants, colours and noise from the game Gergasi, which is in the repository
`asset-naker`. The result is in `art/`, so you only need it after a change.
`node tools/make_heroes.mjs` draws the heroes, large and small. It needs nothing else.
`node tools/paint_spire.mjs` paints the picture of the climb, `ui/spire.png`. It needs nothing else.
The font is [Jersey 15](https://github.com/scfried/soft-type-jersey), under the SIL Open Font License (`ui/OFL.txt`).
