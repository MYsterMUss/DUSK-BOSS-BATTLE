# Architecture

How the project is built, and where the next milestones attach. State: milestone 2 of 5, the run (the climb), which takes the place of the campaign in
milestone 5, and battles against armies, which are not in the climb yet.

## Folders

```
./
  battle/     battle.tscn is one fight. battle.gd holds the rules, battle_clock.gd pause and speed, strike_area.gd the ground a blow covers,
              target.gd what can be attacked
  run/        run.tscn is the main scene: run.gd (screens, save), run_state.gd (army, levels, rewards), way_up.gd (the picture of the climb with its signs),
              painting.gd (the picture and the places on it), backdrop.gd (the night behind the screens), glyphs.gd (signs of the foes)
  regiments/  regiment.gd (orders, fighting), spirit.gd (courage, stamina), soldiers.gd (the numbers), placement.gd (where a formation stands), regiment_view.gd (drawing)
  bosses/     boss.gd (state machine), boss_part.gd, boss_rig.gd (base for movement), stone_block.gd, umberdial/, cairn/, dolmen/, menhir/, orrery/, bastion/, maw/, briar/ (scene and rig of each)
  command/    commander.gd (mouse, keys, orders), powers.gd (the commands of the standard), enemy_commander.gd (leads an enemy army), camera_rig.gd
  field/      battlefield.gd (height, river, paths, trees, all from a seed)
  effects/    gpu_ring.gd (many short-lived things), shots.gd, effects.gd (dust, lamps, beam, rubble)
  shaders/    see "Shaders"
  data/       schema/ (what a file may contain), rules.tres, heroes/, powers/, regiments/, formations/, bosses/, armies/, battles/. All numbers of the game live here
  art/        pictures made by tools/make_art.mjs, meshes built in code, materials
  ui/         HUD, theme, font, kit.gd (colours and boxes of the screens), blueprint.gd (the parts of a giant), spire.png
  tests/      run.gd, test_*.gd, captain.gd (a simulated player), tune.gd (plays battles and prints the result), skirmish.gd (the same against armies)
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
└─ Umberdial          added when the battle loads, from BossDef.scene
    ├─ Rig            umberdial_rig.gd
    ├─ FEET           BossPart with two limbs
    └─ Body           DIAL, CORE, WEIGHTS, each a BossPart made of StoneBlocks
```

## One step of a battle

`Battle.tick(dt)` moves everything in a fixed order: clock, commands, boss, enemy commander, regiments of the player, enemy regiments, shots,
effects, marks on the ground. Nothing else
advances the battle. So a test can play four minutes in a few seconds, without a screen, and gets the same battle.
A pause sets `Engine.time_scale` to 0. Camera, orders and signs use real time and go on.

## Soldiers

A soldier is 12 numbers: where he started, where he goes, when he left, when he arrives, his state, where he looks. An order writes
them once. The shader works out where he is in every frame, and `Soldiers.at()` does the same sum when a rule needs to know.

- A marching regiment costs the processor nothing. 3,120 soldiers in battle: 0.5 ms a frame (processor only, measured without a screen)
- The numbers go to the graphics card as one small picture for each regiment, and only when they changed
- **If you change the sum, change it in both places**: `regiments/soldiers.gd` and `shaders/regiment.gdshaderinc`

## Data files

| Resource | Holds | Read since |
|---|---|---|
| `RegimentDef` | role, numbers, body, melee, shooting, spirit, look, the formations it knows | M1, M2. `xp_veterancy_level` waits for M5 |
| `FormationDef` | shape, spacing, protection, brace, speed, attack, charge, reload | M1 `line` and `battery`, M2 the five battle formations |
| `RulesDef` | steps and effects of courage and fatigue, rally, charge, brace. One file for a battle: `data/rules.tres` | M2 |
| `BossDef` | scene, parts, attacks, movement, terror, stagger | M1, terror M2 |
| `BossPartDef` | health, armour, posture (M2), what guards it, who can reach it, when it cracks, when the boss goes down | M1 |
| `BossAttackDef` | circle or lane, size, range, warning time, harm, shock to leadership (M2), the part it needs | M1 |
| `HeroDef`, `PowerDef` | a people and its commands: `data/heroes/`, `data/powers/` | the heroes |
| `RunDef`, `BoonDef`, `AffixDef` | the climb: `data/run/` | the run |
| `ArmyDef` | an enemy army: eight regiments in the order they join, and how they line up. `data/armies/` | the armies |
| `BattleDef` | land, seed, army of the player, a boss **or** an enemy army and its size, rules, deployment line | M1 |

`problems()` of `RegimentDef`, `FormationDef`, `RulesDef`, `BossDef`, `ArmyDef` and `BattleDef` says what is wrong with a file. The tests call them for every file.

## The run

`RunState` is one climb without any screen, so tests and `tests/climb.gd` play whole runs. `Run` only shows it.

```
ROUTE ─ fight() ─> Battle ─ ended ─> after_battle() ─> REWARD ─ take() ─> ROUTE, one level up
   └─ camp() ─> one level up              ├─ the last level was won ─> WON
                                          └─ lost ─> LOST
```

- `battle_def()` builds a `BattleDef` from copies. The files in `data/` are never changed: scaling, traits, boons and experience go into the copies
- A regiment keeps its place in `BattleDef.army`, so `after_battle()` reads the survivors by number
- `met` puts new foes first, `path` is what the picture of the climb shows on the levels below, `trophy` is what the last giant left behind
- All chance comes from the seed, the level and a word (`_dice`). Nothing about it is saved, and loading does not change what is offered
- `Battle.left` tells the run that the player has read the result. Without a listener the battle starts again, so it also works alone
- A new foe: a scene, a rig and files as below, then add it to `foes` in `data/run/climb.tres`. Its last part must be called `CORE`

## Spirit

`Spirit` holds leadership and stamina of one regiment and knows nothing else. `Regiment._feel()` tells it about terror, commanders, marching and hills,
`Regiment.suffer()` about losses, `Battle` about routs nearby and broken parts.

```
STEADY 70 ─ SHAKEN 40 ─ WAVERING 15 ─> ROUTING ─ leadership 40 ─> obeys again, usual formation, looks at the boss
                                          └─ reaches the edge of the field ─> gone (Soldiers.Mode.GONE)
```

- `Regiment.obeys()` is false while it runs. Every order asks it, so use it and not `is_alive()` for anything a player commands
- `ROUTING` lasts until the rally, even while leadership rises on the way
- The battle is lost when no regiment obeys

## Formations

A `Placement` carries its `FormationDef`, so the preview, the order and the soldiers use the same shape. `Regiment.form` is the present one.
In melee a formation either wraps around the limb (`wraps`) or keeps its shape and brings its front there. A square stays where it is while the limb is
within its spears: moving would end the brace.

- **Brace**: a formation with `brace` that has stood for `brace_seconds`. Its men are heavier, and `BossPart.jolt()` gives the blow back. That also wears
  down `posture`: at zero the boss staggers
- **Charge**: contact after a run of `charge_run`. The bonus fades over `charge_seconds`

## Heroes

A `HeroDef` is a people: the guard, four commands, a gift, two boons, the first army and the recruits. `RunState.hero` leads a climb, `HeroDef.lead()` puts a
hero into any other battle, and `BattleDef.hero` tells the screen who it is. Without a hero plain standard bearers lead, as in the tests of milestone 2.

- On the field a hero is soldier 0 of the guard, with `leader_health`. So marching, blows and falling are the same sums as for everybody. `RegimentView` draws
  soldier 0 from `art/hero_sprites.png` and hides him among the others
- `Regiment.has_leader()` is false once the hero falls. `Powers.bearer()` asks it, so then nobody gives commands
- A new hero: a file in `data/heroes/`, a guard in `data/regiments/`, commands in `data/powers/`, two pictures in `tools/make_heroes.mjs`, and a place in
  `heroes` of `data/run/climb.tres`

## Commands

`Powers` holds resolve and decides who feels a command, `Regiment.feel_power()` and `Boss.feel_power()` do the rest. Different commands on one regiment multiply. A `PowerDef` is numbers only, so a new command is a new file
in `data/powers/`, a place in `powers` of a hero. The keys are in `Commander.POWERS`. `Battle.show_power()` draws the ring, the chains, the mist and the dome.

## Giants that break the rules

Each of these is a switch in `BossDef`, `BossPartDef` or `BossAttackDef`, so another giant can use it:

- **Side**: `BossPart.side()` says what a blow is worth from there (`front_harm`, `rear_harm`, `front_guard`). A regiment that attacks a part which is weak from
  behind walks around the boss first (`Regiment._go_around()`)
- **Flight**: `flies`. `Boss.is_low()` decides whether melee reaches it. It falls for `fall_seconds`, and the ground shows where. If nobody can shoot any more, it
  comes down, so no army is without a chance
- **March**: `marches`. It walks to `BattleDef.camp`, and `Battle.lose_camp()` ends the battle. Braced regiments in front of it (`is_in_the_way()`) slow it down
- **Phases**: `phase_at` and `from_phase`. They never go back
- **Attacks**: `copies` land together, `at_once` hits a whole lane, `lands` brings a flyer down, `Aim.BEHIND` strikes at its own back

Riftmaw uses the hop of the Cairn and opens its jaw during windup. Ashroot uses the floating wards of the Menhir and opens the seed pods before a root lash.
Both use `needs_part` to disable the ranged attack when the guard breaks. The stone shader reads `surface_row` and `core_row` from the material, so detached blocks keep their colours.

## Armies

`BattleDef` has a `boss` or an `enemy`, never both. So `Battle.boss` is null in a battle against an army, and `Battle.enemies` is empty in one against a giant.
`Battle.regiments` is always the army of the player alone. `friends_of()`, `foes_of()` and `focus()` answer for both sides.

- **`Target`** is the base of `BossPart` and `Regiment`: what can be attacked. Orders, missiles and signs ask only a `Target`, so they do not care which it is
- **Front to front**: `Regiment._face_up()` places an attacker before the side of the foe that he came from. The distance between both middles is half of each
  regiment along that way (`half_size_along()`, from the ranks that are really there) and `melee_gap`. Two that come at each other meet halfway. Whoever stands
  there and still reaches nobody steps closer, because men who are few or squeezed at the edge do not stand where full ranks would
- **Blows**: every man strikes the soldier nearest to him, also without an order (`Regiment._fight_men()`). Its numbers are in the group "Men against men" of `RulesDef`
- **Courage**: a regiment that breaks frightens its own side and gives the other side heart. The battle ends when one side has nobody left who obeys
- **`EnemyCommander`** thinks once in `enemy_thinks` seconds and gives orders through `Commander.order_*`, like the player. The line goes forward together, spears
  turn to riders, riders go around to whoever shoots. The last bows close in after `enemy_patience`, so every battle ends. It uses no chance

## Missiles

`Shots` draws them and brings the harm when they land. `Battle.line_of_fire()` gives the ground that a flat shot crosses below head height. Each machine
checks it before it shoots, and whoever steps into it later is hit. High shots never check, but `scatter` of them come down around the foot of the
target and hurt friends within `friendly_fire_radius`. The commander draws the same line and the same arc.

## The boss

```
WAIT ─ battle starts ─> ADVANCE ─ enough soldiers in reach ─> WINDUP ─ warning over ─> STRIKE ─> RECOVER ─> ADVANCE
                           any state ─ a part breaks, the core passes a notch, or posture is gone ─> STAGGER ─ 5 s ─> ADVANCE
                           any state ─ the last vital part breaks ─> DEAD
```

An attack can also `charge` (the boss runs down the lane itself) or be `thrown` (a stone flies there). `Boss` knows only rules. It takes the attack that would hit most soldiers. The area is fixed when the warning starts, and the same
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
| `dome.gdshader` | The dome of Caelum: whole pixels, so everybody below stays visible |
| `prop.gdshader` | Things that only stand there: the tents of the camp |
| `dusk.gdshader` | The sky, the aurora and the clouds of the climb. Not used since the climb has its picture `ui/spire.png` |
| `ink.gdshader` | Over the finished picture: dark lines, a light rim inside the outline of the boss, haze. `ROUGHNESS` is used as a name tag for what a pixel belongs to |

Readable on purpose: once the battle starts, `land_mute` takes 32% of the colour out of the land and only the land. Regiments wear
colours the land does not have (tested). The boss alone gets the light rim.

The 3D picture is about 360 pixels high (`scaling_3d_mode` nearest). The HUD stays sharp.

## Choices that are not in the brief

- Telegraphs are part of the ground shader, not Decal nodes: they follow slopes and stay crisp in few pixels
- Clicking a part tests its blocks directly, without physics bodies. It works during the pause
- WEIGHTS and FEET have one health bar each, but a ring on every limb
- Muted land, boss rim and telegraphs belong to milestone 4 in the brief. They sit in shaders that milestone 1 needs anyway

- The brief gives leadership 15 to 39 no effect of its own. Here wavering costs 20% of the attack and 25% more reload time, see `data/rules.tres`
- Ballistas hold their fire when friends block the line, because a crew that shoots its own men on purpose feels like a bug

## Where the next milestones attach

| | Attaches to |
|---|---|
| **M3** A giant with walls of light, a giant in segments, terrain | Two folders beside `bosses/umberdial/`, and a sign in `run/glyphs.gd` for each. New shapes in `StrikeArea` for walls and coils. Zones read from `Battlefield` |
| **M4** Portal, buildings, keep, scorch, hitstop | A phase before `Battle.begin()`. A second loss condition in `_finish()`. A damage picture read by `land.gdshader`. Hitstop in `BattleClock` |
| **M5** Trailer | The map, experience and upgrades are in `run/` now. A trailer can script `Commander.order_*` in `battle.tscn` |
