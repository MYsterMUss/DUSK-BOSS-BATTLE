# Titan field guide

On the opening map, choose **White Spire** for the Orrery or **Desert Canyon** for the Bastion. Grassy River and Classic skirmish still feature the Trilith. Press Tab to inspect live part health, armour and vulnerabilities. Click an exposed row to order selected units to attack. Space pauses the battle while you reposition.

## The Orrery · White Spire · two diamonds

Hold the lancers in reserve. Put crossbows and batteries on one wing at a time. If you struggle with wind, break the gyro rings first. With the second anchor nearly gone, stage your lancers just outside the crash radius. Once the ring disappears, attack Zenith. Chrono-Anchor buys another 2.5 seconds.

| Phase | Trigger | Decision |
|---|---|---|
| 1 · Glide | Both anchors intact | It flies 20 m above the field. Only ranged attacks can connect. Rings cut airborne damage to other parts by 30%. Full posture interrupts a windup but cannot expose the core. |
| 2 · Gale | Either anchor breaks | Downdrafts halve missile damage for five seconds when firing from ground at or below the titan. Destroying the rings stops the wind immediately. |
| 3 · Eclipse | Both anchors break | Flee the marked crash circle for 1.5 seconds. On impact a crater forms and Zenith opens. Melee has six seconds at 2.5× stagger damage. If it survives, it lifts to 13 m. Ranged units can keep firing and full posture grounds it again. |

| Part | HP | Base armour | Break effect |
|---|---:|---:|---|
| Left and right wing anchors | 12,500 each | 52 | Advance one phase per anchor |
| Gyro rings | 9,500 | 38 | End wind and airborne shielding |
| Drop talons | 7,400 | 25 | Cancel close dives |
| Zenith core | 69,000 | 15 | Victory |

| Attack | Warning | Impact zone | Damage at centre | Cooldown |
|---|---:|---|---:|---:|
| Lens shards | 1.9 s | 8 m radius | 150 | 6.5 s |
| Talon dive | 1.5 s | 11 m under boss | 195 | 8 s |
| Downdraft | 1.6 s | 14 m radius plus wind | 38 | 10 s |
| Crash | 1.5 s | 12 m under boss | 210 | Once |
| Eclipse shower | 1.4 s | 10 m radius | 135 | 5 s |

**Orrery Feather** grants 20% faster friendly projectiles and removes the wind penalty for the rest of this hunt.

## The Bastion · Desert Canyon · three diamonds

The distance on the HUD counts down to a breach. Leave a stationary spear unit braced with F in front of the tracks. Send lancers wide with a move order and wait until they reach the far side before ordering an attack on the kiln. Rotate the camera with Q or E to see the exhaust. Use the mortar to fire over the shutter from the start.

| Phase | Trigger | Decision |
|---|---|---|
| 1 · March | 82 m from breach | The Bastion heads straight toward the Keep at 1.48 m/s. It never turns to chase a decoy. Watch for roof shells. |
| 2 · Breach | 66 m left or kiln at 66% | A striped lane marks a ram. The whole lane hits at once. The engine stops during the warning. |
| 3 · Overdrive | 26 m left or kiln at 33% | Pace increases by 65%. A radial vent threatens flankers. Zero metres loses the battle even with a surviving army. |

| Part | HP | Base armour | Break effect |
|---|---:|---:|---|
| Shutter | 16,000 | 82 | Remove frontal protection and cancel ram |
| Counter-mortars | 12,000 | 36 | Stop shelling. Ranged attacks only. |
| Track skids | 16,000 | 40 | Four-second stagger, then 42% of normal pace |
| Rear kiln | 110,000 | 20 | Victory |

| Attack | Warning | Impact zone | Damage at centre | Cooldown |
|---|---:|---|---:|---:|
| Counter-mortar | 2.2 s | 9 m radius | 185 | 7 s |
| Battering ram | 1.6 s | 16 m long, 18 m wide, rounded ends | 215 | 6 s |
| Kiln vent | 1.25 s | 13 m radius | 126 | 5 s |

The front and rear arcs each span 120 degrees. Frontal direct fire deals 10% while the shutter stands. Direct melee orders from the front meet the shutter first. Rear hits on the kiln deal triple damage. High-arc artillery bypasses both multipliers. Missile direction uses the launch position of the volley. Melee uses the regiment centre at contact. A braced spear centre up to 13 m ahead and within 13 m of the road centre cuts pace to one quarter, stacking with broken skids.

**Rampart Hinge** grants braced spear regiments 25 extra armour and frontal knockback immunity. Both named relics also give one extra Focus per second. Choosing intel or a wall instead forgoes the relic.

## Godot resources

Open [orrery.tres](../data/bosses/orrery/orrery.tres) or [bastion.tres](../data/bosses/bastion/bastion.tres) in the inspector. Each BossDef references a scene, phase names, tactics, movement and stagger settings, plus embedded BossPartDef and BossAttackDef resources. A part ID must match a BossPart node. The rigs build the articulated blocks when the scene starts.

The phase is independent of the action state. Each phase uses the shared Advance → Windup → Strike → Recover loop, with Stagger and Dead interrupts. Eligible attacks compete by how many soldiers they can hit. The warning locks the same StrikeArea used for damage. Breaking a required part cancels its pending strike. The Orrery triggers its crash directly on the second wing break. Meridian Dome protects against projectiles and beams. Physical strikes still hit through it.

Run `godot --headless --path . -s tests/run.gd -- titans` after import for focused coverage. The full suite also runs the complete campaign.
