# The Great Hunt

Play one hunt in a single session. Restarting the game resets the map. Three titans approach the Capital Keep. Choose one occupied tile to deploy there. Each encounter starts with a fresh Astral army. Terrain uses the existing dunes, meadow and snow art, with a seed derived from turn and tile. Grassy River and River Ford use the meadow terrain.

| Front | Start | Second tile | Third tile | Final approach |
|---|---|---|---|---|
| West · Bastion | Desert Canyon | Ember Basin | Glass Pass | West Gate |
| Centre · Trilith | Grassy River | Fungal Hollow | River Ford | West Gate |
| East · Orrery | White Spire | Glacial Ridge | Ice Bridge | East Gate |

If both titans reach West Gate, click the name of the one you want to fight. The other keeps moving. See the [titan field guide](titans.md) for their attack patterns and relics.

## Turn rules

The state machine lives in `campaign/hunt.gd`. The map handles selection, battle startup and results in `campaign/map.gd`.

* **Map** lets you intercept or pass. Passing advances every surviving titan.
* **Battle** removes the defeated titan on victory and opens salvage. Losing costs one wall and advances the survivors, including the attacker.
* **Salvage** grants one reward and advances the survivors. Harvest Core adds one Focus per second per relic. Autopsy Blueprint adds 15 percentage points of armour piercing for the rest of the hunt, once. Fortify Keep adds a wall.
* **Advance** moves each surviving titan one edge and increases its age. At age two, armour against flat shots increases by 25% multiplicatively, capped at 95%. The trait persists through breaches. A breach costs a wall and sends the attacker back to its second tile.
* **End** occurs at zero walls or after the last victory and reward. You start with one wall.

## Grassy River and the Trilith

1. Place Meridian Halberdiers ahead of the batteries. Select the spears and press F to brace. They must stand still. Moving or attacking cancels the stance. Bracing multiplies knockback resistance by 3.5 and reflects four posture points per soldier hit by physical blows, capped at 50 per regiment per blow.
2. Aim Z at the chest. Order Helio batteries and Astrolabe Crossbows to fire. The Orrery Mortar fires high arcs that bypass the hardened trait. Heavy volleys build nine posture points. Vaelor directs the fight from the rear at (0, 27). Ranged units within 45 m reload 10% faster.
3. Press X over troops in a beam lane. The gold rim marks a 20 m radius. Each soldier inside takes 60% less beam damage for six seconds. Prism Wardens protect nearby regiment centres within 14 m for 20% when the Dome does not cover the soldier.
4. At 100 posture the boss drops for five seconds. Order Solstice Lancers at the exposed core. Starting an attack more than 12 m away grants a first-hit charge bonus for six seconds unless exhausted. C extends the stagger by 2.5 seconds and eases fatigue near the cursor. When the boss rises, intact chest armour covers the core again.
5. Use V on the chest below 40% health to remove it permanently. Destroy the core to win.

Vaelor starts with 100 Focus and regenerates 1.5 per battle second. Z adds 35 piercing points for ten seconds. The dock shows costs or remaining cooldowns. B on a card means braced and ! marks fatigue at or above 66, which slows reloading. Space pauses combat and cooldowns while you issue commands.

## Content boundaries

Hero definitions and ability descriptions live in `data/heroes`. Vaelor has battle logic in `battle/vaelor.gd`. The remaining three heroes are archive previews. The six new regiments reuse existing sprite rows and machines. Each front has its own boss scene and rig. The archive describes planned abilities too, including leadership effects that the battle simulation does not yet model.

Run `godot --headless --path . -s tests/run.gd -- hunt` after import for campaign checks.
