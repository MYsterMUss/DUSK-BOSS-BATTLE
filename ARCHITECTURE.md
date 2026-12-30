# Architecture

How the project is built, and where the next milestones attach. State: milestone 1 of 5.

## Folders

```
boss_rts/
  battle/     battle.tscn is the main scene. battle.gd holds the rules, battle_clock.gd pause and speed, strike_area.gd the ground a blow covers
  regiments/  regiment.gd (orders, fighting), soldiers.gd (the numbers), placement.gd (where a formation stands), regiment_view.gd (drawing)
  bosses/     boss.gd (state machine), boss_part.gd, boss_rig.gd (base for movement), stone_block.gd, trilith/ (scene and rig of one boss)
  command/    commander.gd (mouse, keys, orders), camera_rig.gd
  field/      battlefield.gd (height, river, paths, trees, all from a seed)
  effects/    gpu_ring.gd (many short-lived things), shots.gd, effects.gd (dust, lamps, beam, rubble)
  shaders/    see "Shaders"
  data/       schema/ (what a file may contain), regiments/, formations/, bosses/, battles/. All numbers of the game live here
  art/        pictures made by tools/make_art.mjs, meshes built in code, materials
  ui/         HUD, theme, font
  tests/      run.gd, test_*.gd, captain.gd (a simulated player), tune.gd (plays battles and prints the result)
```

## Scene tree

```
Battle (battle.gd, has a BattleDef)
├─ Clock              pause, half and double speed
├─ Air, Sun
├─ Field              Ground, Trees, Grass
├─ Army               one Regiment for each entry of BattleDef.army
│   └─ Regiment
│       └─ View       People (MultiMeshInstance3D), Machines (MultiMeshInstance3D), Banner
├─ Shots              MultiMeshInstance3D, arrows and bolts
├─ Effects            Puffs (MultiMeshInstance3D), Beam, BeamLamp, rubble
├─ Commander          Preview (MultiMeshInstance3D), Arrows
├─ CameraRig          Camera, Ink (full-screen pass)
├─ Hud                Signs (rings, selection box), Screen (panels)
└─ Trilith            added when the battle loads, from BossDef.scene
    ├─ Rig            trilith_rig.gd
    ├─ LEGS           BossPart with two limbs
    └─ Body           CHEST, CORE, ARMS, each a BossPart made of StoneBlocks
```

## One step of a battle

`Battle.tick(dt)` moves everything in a fixed order: clock, boss, regiments, shots, effects, marks on the ground. Nothing else
advances the battle. So a test can play four minutes in a few seconds, without a screen, and gets the same battle.
A pause sets `Engine.time_scale` to 0. Camera, orders and signs use real time and go on.

## Soldiers

A soldier is 12 numbers: where he started, where he goes, when he left, when he arrives, his state, where he looks. An order writes
them once. The shader works out where he is in every frame, and `Soldiers.at()` does the same sum when a rule needs to know.

- A marching regiment costs the processor nothing. 3,120 soldiers in battle: 0.29 ms a frame (processor only, measured without a screen)
- The numbers go to the graphics card as one small picture for each regiment, and only when they changed
- **If you change the sum, change it in both places**: `regiments/soldiers.gd` and `shaders/regiment.gdshaderinc`

## Data files

| Resource | Holds | Read since |
|---|---|---|
| `RegimentDef` | role, numbers, body, melee, shooting, look | M1. `melee_defense`, `charge_bonus`, `brace_multiplier`, `friendly_fire_radius`, `base_leadership`, `fatigue_drain` wait for M2, `xp_veterancy_level` for M5 |
| `FormationDef` | spacing, usual width, smallest width and depth | M1 has `line` and `battery`. M2 adds the five battle formations |
| `BossDef` | scene, parts, attacks, movement, stagger | M1 |
| `BossPartDef` | health, armour, what guards it, who can reach it, when it cracks, when the boss goes down | M1 |
| `BossAttackDef` | circle or lane, size, range, warning time, harm, the part it needs | M1 |
| `BattleDef` | land, seed, boss, army, deployment line | M1 |

`RegimentDef.problems()` and `BossDef.problems()` say what is wrong with a file. The tests call them for every file.

## The boss

```
WAIT ─ battle starts ─> ADVANCE ─ enough soldiers in reach ─> WINDUP ─ warning over ─> STRIKE ─> RECOVER ─> ADVANCE
                           any state ─ a part breaks, or the core passes a notch ─> STAGGER ─ 5 s ─> ADVANCE
                           any state ─ the last vital part breaks ─> DEAD
```

`Boss` knows only rules. It takes the attack that would hit most soldiers. The area is fixed when the warning starts, and the same
`StrikeArea` draws the warning and does the harm. `BossRig` only shows the state, so a new boss is a scene, a rig and `.tres` files.

A part goes from INTACT to CRACKED (less armour) to SHATTERED (its blocks fall off, except those marked `core_piece`).

## Shaders

| File | Job |
|---|---|
| `ramp.gdshaderinc` | Materials are rows of 8 colours on a picture. Also noise, cloud shadows and `mute()` |
| `ramp_light.gdshaderinc` | `light()`: sun and shadow choose the step on the ramp. Lamps (core, beam, blows) add real coloured light in bands, on land, soldiers and stone |
| `land.gdshader` | Grass, paths, shore, water, and the warnings of the boss |
| `soldier.gdshader` | Places, turns and animates the drawings. Whole pixels, so nothing flickers. Outline when selected |
| `machine.gdshader` | Siege machines, from the same soldier numbers |
| `plant.gdshader`, `puff.gdshader`, `shot.gdshader`, `beam.gdshader` | Trees and grass, smoke and sparks, arrows, the beam |
| `stone.gdshader` | Blocks: cracks, glow, carvings |
| `ink.gdshader` | Over the finished picture: dark lines, a light rim inside the outline of the boss, haze. `ROUGHNESS` is used as a name tag for what a pixel belongs to |

Readable on purpose: once the battle starts, `land_mute` takes 32% of the colour out of the land and only the land. Regiments wear
colours the land does not have (tested). The boss alone gets the light rim.

The 3D picture is about 360 pixels high (`scaling_3d_mode` nearest). The HUD stays sharp.

## Choices that are not in the brief

- Telegraphs are part of the ground shader, not Decal nodes: they follow slopes and stay crisp in few pixels
- Clicking a part tests its blocks directly, without physics bodies. It works during the pause
- ARMS and LEGS have one health bar each, but a ring on every limb
- Muted land, boss rim and telegraphs belong to milestone 4 in the brief. They sit in shaders that milestone 1 needs anyway

## Where the next milestones attach

| | Attaches to |
|---|---|
| **M2** Leadership, fatigue, five formations, brace, two kinds of artillery | A `Spirit` object in `Regiment.tick()`. More `FormationDef` files, with effects on harm and spacing. `mass` and `brace_multiplier` in `Regiment.suffer()`. Line of sight in `Regiment._shoot()` |
| **M3** Strider, Worm, terrain | Two folders beside `bosses/trilith/`. New shapes in `StrikeArea` for walls and coils. Zones read from `Battlefield` |
| **M4** Portal, buildings, keep, scorch, hitstop | A phase before `Battle.begin()`. A second loss condition in `_finish()`. A damage picture read by `land.gdshader`. Hitstop in `BattleClock` |
| **M5** Map, experience, upgrades, trailer | A scene that writes a `BattleDef` and starts `battle.tscn` with it |
