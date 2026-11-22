# v10 - realistic movement, vehicle abilities, flags, scoreboard

## Movement (scripts/motion.gd, data/logistics.json -> "motion")
* Ground units no longer move at constant speed in straight lines. Vehicles accelerate, brake to a stop, follow their heading with a
  limited turn rate. Tracked vehicles pivot on the spot, wheeled ones and trucks must roll to steer (wide arcs). Move orders brake before the destination.
* Soldiers jog when no enemy is near, bound slowly under fire, tire (stamina) and recover, bob while running, weave slightly,
  kneel when standing and fighting. Each soldier has a personal pace.
* Machine guns, mortars, snipers, ATGM teams must stand still briefly to set up before firing (motion.gd SETUP).
* Artillery / tank destroyers always, and tanks without a gun stabiliser (WW2 armies), must almost stop to shoot.
* Per-unit overrides in data: accel_time, brake_time, turn_rate, pivot_rate, run_mult, setup_time, halt_to_fire.

## Vehicle abilities (scripts/abilities.gd)
hull_down (tanks, +4 armour when still), aps (modern MBTs shoot down one AT missile every 12 s), stabilizer (modern armour fires on the move),
amphibious (modern armoured cars / APCs swim rivers), shoot_scoot (artillery relocates after a salvo).

## UI
* Health bars are smooth: no segments, no armour nubs (unit overlay, selection panel, capital bars).
* Flags for all 8 armies (scripts/flags.gd, drawn procedurally; drop res://assets/flags/<faction_id>.png to override).
  Shown on units, as waving flags over capitals, in the top bar, the prematch screen and the scoreboard.
* Scoreboard (Tab or click the clock; also the end-of-battle screen): capital HP, funds, income, army size, zones, buildings,
  kills by type, losses, kill/loss ratio, damage dealt, value destroyed, spent/earned, missiles. Stats are saved with the game.
