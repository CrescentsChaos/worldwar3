# Modding guide: nations, armies, units, weapons

Everything is data. You never touch GDScript to add content. After any change run

    python3 tools/check_data.py        # finds typos, unknown ids, missing weapons / cargo / sprites

## 1. Add a new nation / army

Fast way (copies an existing army, renamed):

    python3 tools/new_army.py poland "Polish Army" --from us_army --era "Modern (2020s)"

or by hand: copy `data/factions/us_army.json` to `data/factions/poland.json`. The file name is the army id.
It appears in the prematch screen, in the Arsenal and in the random enemy pick automatically (no code, no list to edit).

An army file:

| key | meaning |
|---|---|
| `name`, `era`, `tagline`, `desc` | shown on the prematch screen |
| `mods` | army perks. `{"match": "tab:vehicles", "hp": 1.1, "cost": 0.9}` multiplies numeric stats. `match` is `all`, `tab:<tab>`, `role:<role>`, `id:<slot>` or `kind:<unit/structure/strategic>` |
| `income`, `money` | economy multipliers (1.0 = normal) |
| `ban` | slot ids this army cannot build, e.g. `["battleship", "nuke"]` |
| `names` | slot id -> display name. Only a fallback: units without a `roster` row keep the generic stats but get this name |
| `roster` | slot id -> complete army specific unit (see section 2) |
| `strategies` | 3 doctrines. Each has `name`, `desc`, `style` (offense / defense / air / naval / missile / infantry, steers the AI), `mods`, `income`, `money` and `setup`: the free starting force `[kind, slot, x, y, count]` |

Minimum for a working army: `name` and `strategies`. Anything you leave out uses the generic slot.

## 2. Add or change a unit of an army

A `roster` row replaces the slot's stats. Give only what is different, the rest is inherited from the slot
(`data/units/<tab>.json`):

    "rifleman": {
      "name": "Kar98k Schuetze", "class": "Bolt-action rifleman", "desc": "...", "specs": "7.92 mm | 5-rd",
      "hp": 70, "speed": 52, "range": 135, "damage": 9, "cooldown": 1.1, "cost": 45,
      "weapon": "dmr", "sprite": "mynation_rifleman"
    }

* Sprite: `assets/sprites/<army>_<slot>.png` (top-down, facing right). `"sprite"` points at a different file if you want to reuse art.
* Each row can override ANY engine field: `weapon`, `seats`, `cargo`, `supply_cap`, `pierce`, `vs`, `splash`, `proj`, `ammo`, `flight`...
* Costs are not computed for you in hand-edited JSON. Set `cost`. (`tools/build_rosters.py` + `tools/rosters/<army>.py` is the
  optional generator the bundled armies use: it derives costs from stats.)

## 3. Add a brand-new slot (a unit every army can build)

Add an entry to `data/units/<tab>.json` (`infantry`, `vehicles`, `air`, `navy`). Copy a similar entry and change it, give it a
new key and a `tab`. It shows up in every army (generic stats), then add `names` / `roster` rows per army if you want them
different. Put its art in `assets/sprites/<key>.png` (missing art = a drawn placeholder). Useful fields:

| field | meaning |
|---|---|
| `role` | `infantry`, `light`, `armor`, `artillery`, `anti_air`, `anti_armor`, `air`, `bomber`, `ship`, `sub`, `carrier`, `logistics`, `transport`, `support` |
| `requires` | `barracks`, `factory`, `airbase`, `port`, `tech`, `radar`... a living building providing it |
| `domain` + `draft` | `water` ships; draft 1 = streams, 2 = river, 3 = deep sea |
| `seats` | infantry it carries. Works on vehicles, boats, helicopters and planes |
| `supply_cap`, `supply_rate`, `supply_radius` | crates it carries; units inside the radius reload from it; Y drops a crate |
| `cargo` | squad that comes with it when built (list of infantry slots) |
| `board_range` | how far from the hull infantry can climb aboard (boats board from the beach) |
| `flight` | `fighter`, `strike`, `bomber`, `orbit`, `drone`, `heli`, `cargo` (airdrops) |
| `weapon` | infantry only: id from `data/weapons.json`; `weapon_lock: true` = cannot be re-armed |

Set `"tab": "hidden"` for helper units that must not appear in the build menu or be bought by the AI (the supply crate).

## 4. Infantry weapons

`data/weapons.json`. The weapon a soldier carries decides what he can do:

* `dmg`, `rng`, `cd`, `ammo`: multipliers relative to the assault rifle (1.0).
* `proj`, `targets` (`ground` / `air`), `vs` (damage vs infantry / vehicle / armor / structure / air), `pierce`, `splash`, `prefer`, `suppress`.
* `swap` / `cost`: can a soldier be re-armed with it, and how many supply crates it costs from a truck or crate (depots are free).
* `port`: what the weapon adds to a vehicle when its owner rides inside: `{"dmg": 0.05}` = +5 % damage, `{"pierce": 4}` = armour piercing.

A soldier's own numbers (hp, speed, army modifiers) stay; when he swaps weapons his damage, range, fire rate and ammunition are scaled
from his own stats by the ratio of the new weapon to his native one. Select infantry near a supply point and press **K** to cycle.
Add a weapon: copy an entry, give it a new key. Give a unit `"weapon": "<key>"`.

## 5. Transports, supply and airdrops

* **Land / sea / helicopter transports**: any unit with `seats`. RMB on it with infantry selected = board, `U` dismount, `G` + click =
  drive / sail / fly there and unload. Boats put troops on the nearest shore. Role `transport` units also shuttle troops by themselves.
* **Cargo planes** (`flight: "cargo"`): RMB or `G` + click flies over the point and drops the paratroopers and a supply crate.
  They keep their weapon. Planes wait at the airbase for infantry before the next sortie.
* **Supply**: `supply_cap` units reload friends within `supply_radius`. `Y` drops a crate on the ground. Supply ships do this for the fleet.
* Tuning: `data/logistics.json` -> `transport`, `airdrop` (fall time, scatter, wind, crate size).

## 6. Quick checklist for a new army

1. `python3 tools/new_army.py <id> "<Name>"`
2. Edit `names` / `roster` rows, `mods`, `ban`, the three strategies' `setup`.
3. Optional art: `assets/sprites/<id>_<slot>.png` (see ASSET_GUIDE.md).
4. `python3 tools/check_data.py`, then start the game and pick the army in the prematch screen.

## 4. Army-exclusive units (a unit only ONE army has)

Add a `"units"` block to the army file. Each key is a brand-new unit id (not a slot), it gets its own card in the dock and
only that army can build it:

    "units": { "f15e_strike_eagle": { "from": "light_bomber", "name": "F-15E Strike Eagle", "hp": 300, "speed": 210,
               "sprite": "us_army_f15e", "tab": "air", "requires": "airbase", "cost": 420 } }

`from` copies a slot as a starting point; every field after it overrides. Use `"ban": ["<slot>"]` to hide a generic slot
the army should not have, so the new unit replaces it instead of sitting next to it.
