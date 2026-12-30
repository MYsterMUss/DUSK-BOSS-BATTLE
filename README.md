# Dusk · Astral Spire

This branch preserves the five-floor Astral Spire version. The main game lives on [`main`](https://github.com/MYsterMUss/DUSK-BOSS-BATTLE/tree/main).

Start on **The Astral Spire** and choose **Enter floor 1**. Clear four groups of sentries and choose one of three relics after each victory. Your army returns at full strength on each floor. Take your four relics into the final battle against the Bastion, Trilith or Orrery. Defeat ends the run. Progress lasts for the current session.

Choose **The Great Hunt** for the campaign or **Classic skirmish** for a single fight. You can return to the map before starting a battle.

Regiments against one giant boss, in Godot 4.7. You command formations, not single soldiers.

![The beam of the Trilith burns along a marked lane behind the regiments](docs/battle.jpg)

**The Great Hunt** adds a 12-node campaign to the original Trilith skirmish. See [campaign rules](docs/hunt.md) and the [original architecture](ARCHITECTURE.md).

## Start

Import `project.godot` in Godot 4.7 or newer and press F5. It uses the Forward+ renderer, so it needs a computer with Vulkan,
Direct3D 12 or Metal. It does not run in a browser or on a phone.

In **The Great Hunt**, choose **White Spire** to ground the Orrery, **Desert Canyon** to intercept the Bastion, or **Grassy River** for the Trilith. See the [titan field guide](docs/titans.md) for parts, phases and warning times. **Hero archive** lists all four hero kits. **Classic skirmish** opens the original fight.

## How to play

Click an ability and then its target, or right-click to cancel. For keyboard controls, aim with the mouse and press `Z` to mark a part, `X` to cast Meridian Dome, `C` to extend a stagger or `V` to shatter a weakened plate or shield. Select spears and press `F` to brace. Press `Tab` to inspect the boss and click an exposed row to attack it.

| | |
|---|---|
| Choose | Click, drag a box, `1` to `9`, `Ctrl+A` for all. `Shift` adds |
| Control groups | `Ctrl+1` to `Ctrl+9` stores, `1` to `9` calls |
| Form a line | **Right-drag**: the line you draw is the front rank. Dots show every place |
| Move | Right-click. The regiment keeps its width and looks at the boss |
| Attack a part | Click a ring on the boss, or right-click the stone |
| Stop | `H` |
| Tactical pause | `Space`. Orders still count |
| Speed | Use the speed buttons. In classic skirmish, `Tab` cycles speeds |
| Camera | `W` `A` `S` `D` or the edge of the window, wheel, `Q` and `E`. Close is low, far is steep |

Before you start the battle, regiments stand at once where you put them.

**Against the Trilith**, pin the legs with spears. Crack the chest with ballistas and archers, because arrows alone bounce off. Leave the red
ground before the blow lands. Whenever a part breaks the giant goes down for 5 seconds: send swords and spears at the core.

![Drawing a front line](docs/orders.jpg)

## Change it

Edit part stats, movement speeds and attack timings in the `.tres` files under `data/`. Press F5 to play.

- **A regiment**: copy a file in `data/regiments/`, then add it to `data/battles/meadow_trilith.tres`
- **The boss**: `data/bosses/trilith/`. Its body is `bosses/trilith/trilith.tscn`, and blocks can be moved in the editor
- **Check the balance** without playing. This prints how 3 battles end:

```sh
godot --headless --path . -s tests/tune.gd -- STEADY 1 3
```

With today's numbers a simulated player who follows the advice above won 6 of 6 battles, in 3.5 to 4 minutes. Sending everybody at once, or doing
nothing, lost 3 of 3 each. These are simulated players, not people.

## Tests

```sh
godot --headless --path . --import
godot --headless --path . -s tests/run.gd
```

The first line is needed once. Add `-- orders` to the second to run only `test_orders.gd`. Tested in Godot 4.7.2 on Linux, with a software driver.

## Limits

- **Speed on a real graphics card was not measured.** The processor needs 0.29 ms a frame for 3,120 soldiers, the graphics card is unknown
- No sound yet
- Soldiers walk through the legs of the boss and through each other when regiments cross
- No morale, fatigue, bracing or terrain effects yet: milestones 2 and 3
- **The names Trilith, Strider and Worm, and their lists of parts, come from the game [Torea](https://www.tiktok.com/@toreadev).** The look and code here
  are original. Choose your own names before you publish: `title` in `data/bosses/trilith/trilith.tres`

## Pictures

`node tools/make_art.mjs` draws the soldiers and copies plants, colours and noise from [`../gergasi`](../gergasi/). The result is in `art/`, so you only need it after a change.
The font is [Jersey 15](https://github.com/scfried/soft-type-jersey), under the SIL Open Font License (`ui/OFL.txt`).
