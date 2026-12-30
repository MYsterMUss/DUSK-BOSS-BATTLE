# Notes for coding agents

Read by Codex and other agents that look for `AGENTS.md`. For people, start with `README.md`.

## The project

A roguelike in Godot 4.7: Total War style battles against stone giants with many parts, six levels, the Umberdial (a walking sundial) as final boss. It was exported from the repository `asset-naker`, folder `boss_rts`, after milestone 1.
**Milestones 1 and 2 of 5 the climb (`run/`) with five foes before the Umberdial, and four heroes to choose from are done. The next one is milestone 3**: a giant with walls of light, a giant in segments that coils and burrows (choose names of our own for both), high ground, woods, fords
and boulders. Finish a milestone, with tests, before starting the next. Read `ARCHITECTURE.md` first. Its last table says where each milestone attaches.

**This repository is the main version of the game** (decided by the owner on 2026-12-30). Another version, with a hero and an "Astral Spire", was built by Codex
and was never pushed here. Do not continue that one, and do not replace this one with it. If something from it is wanted, push it to a branch of its own and bring over single parts.

Push unfinished work to a branch, too: work that stays on one computer cannot be continued by anybody else.

Setup: Godot 4.7.2 (`https://github.com/godotengine/godot/releases/tag/4.7.2-stable`). In a fresh clone run this once, or class names are unknown:

```sh
godot --headless --path . --import
```

This command also compiles all scripts and shaders. Look for `SCRIPT ERROR` and `SHADER ERROR` in its output: it ends without an error code.

Rules that keep it working:

- Numbers belong in `data/*.tres`, never in code. After changing one, run `tests/tune.gd` (see the README) for STEADY, LINES, RUSH and PASSIVE.
  STEADY should win most battles in 3 to 5 minutes, RUSH and PASSIVE should lose. LINES is STEADY without formations and should need longer
- After a change to `data/run/` or to a foe, run `tests/climb.gd` for STEADY and SLOW. Give the name of a hero as the last word, and compare all four: none should win twice as often as another. STEADY should win most climbs, SLOW about a third, and most of its climbs should reach level 6. Use 20 climbs: few say nothing. `tests/duel.gd` tries one foe alone
- After a change to `foe_*`, to `data/armies/` or to the groups "Men against men" and "Enemy commander" in `data/rules.tres`, run `tests/skirmish.gd`: every army at
  3 regiments with 0 recruits, 5 with 2 and 8 with 5, all heroes in turn. Aims: STEADY wins 5 of 6 in 90 to 180 seconds, RUSH and PASSIVE lose two of three, LINES
  loses more men than STEADY, every battle ends. The README has the last results: the aims for RUSH and PASSIVE, and for STEADY against the strongest armies, are
  not met yet. Give each case its own seeds, or a few lucky armies of the player decide everything
- The whole test run takes minutes. This runs four files at a time: `ls tests/test_*.gd | xargs -n 1 basename | xargs -P 4 -n 1 godot --headless --path . -s tests/run.gd --`
- `RunState` never changes a file in `data/`, only copies
- Only `Battle.tick()` moves the battle. Do not add timers, tweens or `_process` to rules, or tests and pause break
- The place of a soldier is worked out twice, in `regiments/soldiers.gd` and `shaders/regiment.gdshaderinc`. Change both or none
- `battle.boss` is null in a battle against an army. Ask before you use it
- `Battle.regiments` is only the army of the player. The enemy is in `Battle.enemies`, use `friends_of()` and `foes_of()` for rules that hold for both
- Ask `Regiment.obeys()`, not `is_alive()`, before a player may command it: regiments that run are alive
- Orders go through `Commander.order_*`, so mouse, tests and later an AI use the same path
- `StrikeArea` draws the warning and does the harm. Never let the two differ
- Colours come from the ramps (`art/ramp.gd`). A regiment must not wear a colour of the land
- Do not edit `art/*.png` or `ui/spire.png`. Change `tools/make_art.mjs`, `tools/make_heroes.mjs` or `tools/paint_spire.mjs` and run it with Node (see the README)
- Commit the `.uid` and `.import` files that Godot writes. `.godot/` stays out

Traps already met:

- `"" in text` is false in GDScript. The test runner without a name ran nothing because of it
- `_set`, `_get` and a few more names belong to every object in Godot. A helper with such a name does not compile
- `elif a: if b: x()` on one line makes GDScript attach the following `elif` to the inner `if`. Give the inner `if` its own line
- The headless renderer does not store MultiMesh transforms, and its window is not 1280 x 720. Tests must not depend on either
- Without a graphics card, Forward+ still runs on Mesa's software driver: `xvfb-run godot --path . --rendering-driver vulkan`

## Everywhere

- Plain English in text that people read. No idioms
- Say what was tested and what was not. The speed on a real graphics card is still unknown
- The game follows the style of the game Torea. Copy no names, parts, art or text from it, and search the web for a new name before you use it
- Work on a branch and open a pull request. Do not push to `main`
