class_name Motion
extends RefCounted
## Movement physics profiles. Ground units no longer move at a constant speed in a straight line: they accelerate,
## brake, steer with a limited turn rate and (for tracked vehicles) pivot on the spot; soldiers jog, tire, bound under fire.
##
## Every profile can be overridden per unit in data/units/*.json (or a faction roster entry):
##   "accel_time": seconds 0 -> top speed      "brake_time": seconds top speed -> 0
##   "turn_rate": degrees per second at speed  "pivot_rate": degrees per second when (nearly) stopped, 0 = cannot pivot
##   "run_mult": sprint speed multiplier (infantry)   "setup_time": seconds standing still before it may fire
##   "halt_to_fire": true/false - must (almost) stop to shoot
## Defaults per drive type live in PROFILES; tweak them here or in data/logistics.json -> "motion".

const PROFILES := {
	"foot":    {"accel": 0.35, "brake": 0.18, "turn": 520.0, "pivot": 520.0},
	"wheeled": {"accel": 2.4,  "brake": 1.3,  "turn": 80.0,  "pivot": 0.0},
	"truck":   {"accel": 4.2,  "brake": 2.3,  "turn": 52.0,  "pivot": 0.0},
	"tracked": {"accel": 3.0,  "brake": 1.5,  "turn": 100.0, "pivot": 80.0},
	"heavy":   {"accel": 5.2,  "brake": 2.6,  "turn": 64.0,  "pivot": 46.0},
}
## Infantry that carry a heavy weapon: slower sprint, and they must set the weapon up before firing.
const SETUP := {"mg_gunner": 1.1, "mortar_team": 1.8, "sniper": 1.3, "marksman": 0.7, "javelin": 0.9, "bazooka": 0.5}
const HEAVY_FOOT := ["mg_gunner", "mortar_team", "riot_trooper", "javelin", "sniper", "flamer"]


static func profile(drive: String, d: Dictionary, id: String) -> Dictionary:
	var base: Dictionary = GameData.logi("motion", drive, PROFILES.get(drive, PROFILES["tracked"]))
	var p := {
		"accel": float(base.get("accel", 3.0)), "brake": float(base.get("brake", 1.5)),
		"turn": deg_to_rad(float(base.get("turn", 90.0))), "pivot": deg_to_rad(float(base.get("pivot", 0.0))),
	}
	if d.has("accel_time"):
		p["accel"] = float(d["accel_time"])
	if d.has("brake_time"):
		p["brake"] = float(d["brake_time"])
	if d.has("turn_rate"):
		p["turn"] = deg_to_rad(float(d["turn_rate"]))
	if d.has("pivot_rate"):
		p["pivot"] = deg_to_rad(float(d["pivot_rate"]))
	# role tweaks: big guns and rocket launchers are ponderous, scouts are nimble
	match str(d.get("role", "")):
		"artillery":
			p["accel"] = float(p["accel"]) * 1.35
			p["brake"] = float(p["brake"]) * 1.2
		"recon":
			p["accel"] = float(p["accel"]) * 0.6
			p["turn"] = float(p["turn"]) * 1.3
	return p


## Must the unit (almost) stop before it can shoot? Artillery, anti-tank guns and launchers always do; tanks only
## when they have no gun stabiliser (the WW2 armies).
static func halt_to_fire(d: Dictionary, abilities: Array) -> bool:
	if d.has("halt_to_fire"):
		return bool(d["halt_to_fire"])
	if str(d.get("tab", "")) != "vehicles":
		return false
	match str(d.get("role", "")):
		"artillery", "anti_armor":
			return true
		"armor":
			return not abilities.has("stabilizer")
	return false


static func setup_time(d: Dictionary, id: String) -> float:
	if d.has("setup_time"):
		return float(d["setup_time"])
	return float(SETUP.get(str(d.get("archetype", id)), 0.0))
