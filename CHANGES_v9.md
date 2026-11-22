# v9 changes

## UI
* **Radio net** moved to the right column under the stance buttons (it no longer covers the feed, unit card, command panel or minimap), wraps long lines to two rows, collapses to one slim line when idle, hidden during the prep phase.
* **Datasheet** (hover a card) floats above the card tray instead of covering the command panel.
* **Health bars** (scripts/combatant.gd `draw_overlay`): green > amber > red gradient, pale "damage just taken" trail, one segment per ~55 hp (tougher units = more segments), armour pips, team marker, numeric hp when selected, red outline under 25 %, zoom-aware size, passenger pips for transports, ammo / supply bars, weapon tag, stacked status text. Capital bars and the selection card use the same style with the trail.

## Weapons (data/weapons.json)
Infantry carry a real weapon (`weapon` in data/units/infantry.json): damage, range, fire rate, magazine, targets, bonuses vs infantry / vehicles / armour / structures, armour piercing, suppression. **K** re-arms selected infantry standing at a supply point (trucks / crates pay the kit price). Riders add their weapons to the vehicle that carries them (fire ports, ATGM hatches). Weapons survive boarding, dismounting and parachute jumps.

## Transports and logistics
* New: **LCU Landing Craft**, **LST Amphibious Transport**, **Replenishment Oiler**, **C-130J cargo plane**, **CH-47F Chinook**; patrol boats and gunboats seat troops; UH-60 carries more supplies.
* Boats: infantry board from the beach, troops land on the nearest shore (G + click on a coast), automatic shuttle runs for AI / auto boats, supply ships reload the fleet.
* Helicopters and boats never unload people into the water any more.
* **Cargo planes**: RMB / G + click = run over the point, paratroopers (with their weapons) and a supply crate float down under parachutes (`scripts/airdrop.gd`). Planes reload at the airbase from infantry waiting nearby.
* **Y** drops a supply crate from any carrier with 150+ crates (trucks, helis, planes). Crates are temporary supply points anyone nearby reloads from.

## Modding
MODDING_GUIDE.md, tools/new_army.py (scaffold a nation), tools/check_data.py (validator), tools/generate_transport_sprites.py (placeholder art).
