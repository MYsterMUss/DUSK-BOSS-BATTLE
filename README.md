# Boss battle RTS

Regiments against one giant boss, in Godot 4.7. You command formations, not single soldiers.

![The beam of the Trilith burns along a marked lane behind the regiments](docs/battle.jpg)

**Milestone 2 of 5**: one playable battle against the Trilith, a stone gate that walks, with courage, fatigue, five formations and two kinds of
artillery. The plan and the inside are in [ARCHITECTURE.md](ARCHITECTURE.md).

## Start

Import `project.godot` in Godot 4.7 or newer and press F5. It uses the Forward+ renderer, so it needs a computer with Vulkan,
Direct3D 12 or Metal. It does not run in a browser or on a phone.

## How to play

| | |
|---|---|
| Choose | Click, drag a box, `1` to `9` and `0`, `Ctrl+A` for all. `Shift` adds |
| Control groups | `Ctrl+1` to `Ctrl+9` stores, `1` to `9` calls |
| Form a line | **Right-drag**: the line you draw is the front rank. Dots show every place |
| Move | Right-click. The regiment keeps its width and looks at the boss |
| Attack a part | Click a ring on the boss, or right-click the stone |
| Formation | `Z` shieldwall, `X` spear square, `C` loose, `V` wedge, `B` firing line. The same key again ends it |
| Stop | `H`. A shieldwall or a square braces once it stands still |
| Tactical pause | `Space`. Orders still count |
| Speed | `Tab`: 0.5x, 1x, 2x |
| Camera | `W` `A` `S` `D` or the edge of the window, wheel, `Q` and `E`. Close is low, far is steep |

Before you start the battle, regiments stand at once where you put them.

**How to win**: pin the legs with spear squares. Crack the chest with ballistas and trebuchets, because arrows bounce off. Leave the red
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
regiment wavers, below 15 it runs and does not obey. The turquoise **standard** steadies everybody near it, and brings back those who run. A regiment
that reaches the edge of the field is gone. The battle is lost when nobody obeys any more.

**Fatigue**: marching, wedges, hills and melee tire. Tired men are slower, reload slower and protect themselves worse. Send fresh ones.

**Your own missiles hurt you**: ballistas shoot flat and wait while friends stand in front of them. The orange arrows show the ground to keep free, and it
is much longer when the giant is down. Trebuchets shoot over everybody, but a quarter of their stones miss, and they cannot hit anything near them.

![Drawing a front line](docs/orders.jpg)

## Change it

Every number is in `data/`. Open a `.tres` file in the inspector and press F5.

- **A regiment**: copy a file in `data/regiments/`, then add it to `data/battles/meadow_trilith.tres`
- **A formation**: `data/formations/`. **Courage, fatigue, charge and brace**: `data/rules.tres`
- **The boss**: `data/bosses/trilith/`. Its body is `bosses/trilith/trilith.tscn`, and blocks can be moved in the editor
- **Check the balance** without playing. This prints how 3 battles end:

```sh
godot --headless --path . -s tests/tune.gd -- STEADY 1 3
```

With today's numbers a simulated player who follows the advice above (STEADY) won 6 of 6 battles, in 3.6 to 4.3 minutes. The same player without
formations (LINES) also won 6 of 6, but needed 5.2 to 5.8 minutes. Sending everybody at once (RUSH), or doing nothing (PASSIVE), lost 6 of 6 each. These are
simulated players, not people.

## Tests

```sh
godot --headless --path . --import
godot --headless --path . -s tests/run.gd
```

The first line is needed once. Add `-- orders` to the second to run only `test_orders.gd`. Tested in Godot 4.7.2 on Linux, with a software driver.

## Limits

- **Speed on a real graphics card was not measured.** The processor needs 0.5 ms a frame for 3,120 soldiers, the graphics card is unknown
- No sound yet
- Soldiers walk through the legs of the boss and through each other when regiments cross
- Terrain has no effect on the fight yet, except that hills tire: milestone 3
- Soldiers choose straight ways, so a formation is only in shape when it stands
- **The names Trilith, Strider and Worm, and their lists of parts, come from the game [Torea](https://www.tiktok.com/@toreadev).** The look and code here
  are original. Choose your own names before you publish: `title` in `data/bosses/trilith/trilith.tres`

## Pictures

`node tools/make_art.mjs <folder of gergasi>` draws the soldiers and copies plants, colours and noise from the game Gergasi, which is in the repository
`asset-naker`. The result is in `art/`, so you only need it after a change.
The font is [Jersey 15](https://github.com/scfried/soft-type-jersey), under the SIL Open Font License (`ui/OFL.txt`).
