class_name Combatant
extends Node2D
## Anything that can be shot at and (usually) shoots back: infantry, vehicles,
## aircraft, defensive structures, country buildings and the capital.
## Strategic missiles extend this.
## All positions use `position` (battle-local space) - never global_position.

var battle                      # Battle (untyped to avoid circular type refs)
var id := ""
var kind := "unit"              # unit | structure | national | base | strategic
var def: Dictionary = {}
var team := 0
var hp := 100.0
var max_hp := 100.0
var layer := "ground"           # ground | air | missile
var cls := "vehicle"            # infantry | vehicle | armor | air | structure | missile (used by damage bonuses)
var radius := 14.0
var armor := 0.0
var cooldown_t := 0.0
var target: Combatant = null
var retarget_t := 0.0
var desired_angle := 0.0
var strafe_dir := 1.0           # +1 toward the enemy, -1 back home (bombers)
var lane_y := 300.0
var push := Vector2.ZERO
var vel := Vector2.ZERO          # last movement velocity (for shot leading)
var flash := 0.0
var dead := false
var pending := 0.0              # interceptor damage already in flight at us
var sprite: Sprite2D
var rotates := true
var goal_pos := Vector2.ZERO    # where this unit marches when it has nothing to shoot at
var spawn_t := 0.0              # country buildings that train free units
var heal_t := 0.0
var _drawn_hp := -1.0
var _drawn_off := false
var domain := "land"            # land | water (ships) | sub (submarines) | amphib (divers)
var draft := 1                  # lowest water kind a ship can sail on (1 stream, 2 river, 3 deep sea)
var path: PackedVector2Array = PackedVector2Array()   # waypoints around rivers / along waterways
var path_i := 0
var path_t := 0.0
var path_goal := Vector2.ZERO
var _cd: Dictionary = {}        # draft -> [distance from here to the nearest water, time stamp]
var _submerged := false
var order := "auto"             # auto (AI marches on its own) | hold | move | attack_move
var order_pos := Vector2.ZERO
var selected := false
var overlay: Overlay = null      # health bar + labels, drawn above every sprite and effect
var _spd_mult := 1.0            # settings.move_speed_mult for units (the map is big)
var slow_t := 0.0               # slowed by wire / tank traps while > 0
var slow_m := 1.0
var buff_t := 0.0               # damage aura from an officer / observation post while > 0
var buff_m := 1.0
var lay_t := 0.0                # mine-laying timer (sappers, minelayers)
var trap_t := 0.0               # trap trigger scan timer
var aura_t := 0.0
var sweep_t := 0.0
# --- v6: utility abilities, vision, rotation, radio
var callsign := ""              # radio callsign (made up lazily by Radio)
var facing := 0.0               # sprite rotation of buildings that do not turn by themselves (rotate / place with R)
var abilities: Array = []       # see abilities.gd
var ab_cd: Dictionary = {}      # active ability id -> seconds left
var vision := 0.0               # how far this thing sees (fog of war / spotting)
var spotted := true             # is it visible to the player? (own team: always true)
var explored := false           # enemy buildings stay on the map once seen
var reveal_t := 0.0             # shown for a moment after it fires
var mark_t := 0.0               # painted by a designator: takes +25% damage and stays visible
var still_t := 0.0              # seconds spent standing still
var dug_in := false
var sieged := false
var retreating := false         # badly damaged and heading for a repair point
var repair_spot := Vector2.ZERO
var cargo_loaded := true        # APCs: still carrying their troops
var scout_wp := Vector2.ZERO    # scouts: current patrol point
var scout_wp_t := 0.0
var ab_t := 0.0
var prep_bought := false        # bought during the preparation phase (can be sold for a full refund)
# --- v7: drive, ammunition, supply, transport, flight
var drive := "foot"             # foot | wheeled | truck | tracked | heavy | air | ship (data/logistics.json -> mobility)
var road_mult := 1.0            # speed on roads, relative to the unit's base speed
var off_mult := 1.0             # speed off the roads
var ammo := -1.0                # shots left (-1 = unlimited)
var ammo_max := -1.0
var supply := 0.0               # crates carried (supply trucks / transport helicopters)
var supply_max := 0.0
var seats := 0
var passengers: Array = []      # [{id, hp, ammo}] infantry riding inside this vehicle
var board_target: Combatant = null
var board_cd := 0.0             # just dismounted: do not climb straight back in
var drop_set := false           # transport: unload on arrival at the move destination
var tr_state := "load"          # auto transports: load | go | return
var load_wait := 0.0
var resupplying := false
var supply_spot := Vector2.ZERO
var low_ammo_said := false
var logi_t := 0.0
var flight := ""                # fighter | strike | bomber | orbit | drone | uav | heli | "" (not an aircraft)
var heading := 0.0
var fspeed := 0.0
var fl_mode := "ingress"        # takeoff | ingress | extend | rtb | rearm
var fl_goal := Vector2.ZERO
var fl_t := 0.0
var parked := false             # landed at an airbase / carrier, rearming (hidden, cannot be targeted)
var rearm_left := 0.0
var bank := 0.0
var _nb: Array = []             # nearby things this unit must not overlap (refreshed ~5x per second)
var _nb_t := 0.0
var jam_t := 0.0                # seconds spent unable to make progress (blocked by other units / buildings)
var _ship_ready := false
var _ship_moved := false
var shadow: Sprite2D
var _base_scale := Vector2.ONE
var _tint := Color.WHITE
var _last_mod := Color(-1, -1, -1, -1)
var _drawn_mark := false
var _drawn_ammo := -1
# --- v9: weapons, airdrops, naval transport, health bar polish
var base_def: Dictionary = {}   # the unmodified definition (`def` is rebuilt when an infantry unit swaps its weapon)
var weapon_id := ""             # infantry: the weapon this soldier carries (data/weapons.json)
var ghost_hp := -1.0            # trailing "damage just taken" part of the health bar
var ghost_wait := 0.0
var life_age := 0.0             # supply crates: seconds since they landed
var drop_active := false        # cargo plane: flying a drop run
var drop_zone := Vector2.ZERO
var drop_t := 0.0
var drop_left := 0              # paratroopers still to jump on this pass
var drop_crate_due := false
var _pf: Dictionary = {}        # firepower the passengers add (see passenger_fire)
var _pf_n := -1
var _dock := Vector2(-9999.0, -9999.0)   # nearest land to a ship (where infantry walk to board it)
var _dock_t := 0.0
# --- v10: movement physics (vehicles and soldiers), vehicle abilities, flags
var fwd := 0.0                  # current forward speed of a ground unit (px/s, terrain already applied)
var hull := 0.0                 # heading of a ground unit's body (radians)
var _mp: Dictionary = {}        # movement profile (see motion.gd)
var _phys := false              # ground unit that uses the physics model (vehicles + soldiers)
var _mover := false             # a move command was issued this frame
var _idle_t := 9.0              # seconds since the last move command
var _still := 0.0               # seconds spent standing still (weapon teams need it to set up)
var stamina := 1.0              # soldiers: sprinting drains it
var _winded := false            # soldiers: out of breath, walking until they recover
var gait := 0.0                 # soldiers: step phase (bob)
var _pose := 1.0                # soldiers: body scale (smaller when kneeling / prone)
var pace_k := 1.0               # personal walking speed factor, so a squad never marches in lockstep
var amphib_veh := false         # can swim rivers
var aps_t := 0.0                # active protection recharge
var scoot_t := 0.0              # shoot & scoot: seconds left driving away from the firing point
var scoot_dir := Vector2.ZERO
var _scoot_n := 0
var _halt_fire := false         # must (almost) stop to shoot
var _setup_need := 0.0          # seconds standing still before the weapon can fire
var _flag_pole: Node2D = null
var _orb_best := INF            # closest distance to the point being steered at (anti-orbit watchdog)
var _orb_acc := 0.0             # heading change accumulated without getting closer
var _give_up_t := 0.0           # > 0: stop chasing a point it cannot reach (it was circling it)
var _esc_t := 0.0               # > 0: backing away from whatever it is stuck on
var _esc_dir := Vector2.ZERO
var _esc_flip := 1.0
var _esc_cd := 0.0
var _blk_on := false            # this building is registered as an obstacle for vehicle path planning
var _blk_pos := Vector2.ZERO
var _blk_r := 0.0


func setup(p_battle, p_kind: String, p_id: String, p_def: Dictionary, p_team: int) -> void:
	battle = p_battle
	kind = p_kind
	id = p_id
	def = p_def
	base_def = p_def
	team = p_team
	max_hp = float(def.get("hp", 100))
	hp = max_hp
	layer = str(def.get("layer", "ground"))
	armor = float(def.get("armor", 0))
	domain = str(def.get("domain", "land"))
	draft = int(def.get("draft", 1))
	radius = float(def.get("size", 32)) * float(def.get("radius_k", 0.42)) * GameData.sprite_scale()
	rotates = bool(def.get("rotate", kind != "base" and kind != "national"))
	desired_angle = 0.0 if team == 0 else PI
	lane_y = position.y
	cls = _derive_cls()
	abilities = Abilities.for_def(kind, def)
	vision = Abilities.vision_for(kind, def, cls)
	cargo_loaded = false
	goal_pos = battle.base_pos(1 - team)
	drive = _derive_drive()
	var mob: Dictionary = GameData.mobility(drive)
	road_mult = float(mob.get("road", 1.0))
	off_mult = float(mob.get("off", 1.0))
	if kind == "unit":
		ammo_max = float(def.get("ammo", -1.0))
		ammo = ammo_max
		supply_max = float(def.get("supply_cap", 0.0))
		supply = supply_max
		var pre: Array = def.get("cargo", [])
		seats = maxi(int(def.get("seats", 0)), pre.size())
		for cid in pre:
			passengers.append({"id": str(cid), "hp": -1.0, "ammo": -1.0})
		cargo_loaded = not passengers.is_empty()
		flight = str(def.get("flight", ""))
		if layer == "air" and flight == "":
			flight = "bomber" if bool(def.get("strafe", false)) else ("drone" if bool(def.get("kamikaze", false)) else "heli")
		if is_transport():
			load_wait = float(GameData.logi("transport", "wait_for_load", 18.0))
		if is_fixed_wing():
			_begin_takeoff()
	if kind == "unit":
		_spd_mult = float(GameData.settings.get("move_speed_mult", 1.0))
	lay_t = float(def.get("lay_every", 12.0)) * randf_range(0.3, 1.0)
	_init_weapon()
	ghost_hp = hp
	hull = desired_angle
	pace_k = randf_range(0.94, 1.06)
	amphib_veh = abilities.has("amphibious")
	_phys = kind == "unit" and layer == "ground" and domain == "land" and _speed() > 0.0 \
		and not bool(def.get("kamikaze", false)) and not bool(def.get("strafe", false))
	if _phys:
		_mp = Motion.profile(drive, def, id)
		_halt_fire = Motion.halt_to_fire(def, abilities)
		_setup_need = Motion.setup_time(def, id)


func _derive_cls() -> String:
	match kind:
		"strategic": return "missile"
		"structure", "national", "base": return "structure"
	if domain == "water" or domain == "sub":
		return "ship"
	if layer == "air":
		return "air"
	if str(def.get("tab", "")) == "infantry":
		return "infantry"
	return "armor" if armor >= 8.0 else "vehicle"


## Ground / naval / helicopter units can be commanded. Strafing aircraft and suicide drones fly their own sorties.
func can_take_orders() -> bool:
	return kind == "unit" and _speed() > 0.0 and not bool(def.get("strafe", false)) and not bool(def.get("kamikaze", false))


func set_order(o: String, p: Vector2 = Vector2.ZERO) -> void:
	if not can_take_orders():
		return
	order = o
	jam_t = 0.0
	board_target = null
	drop_set = false
	resupplying = false
	retreating = false                    # a direct order from the player ends a fall-back
	order_pos = p if (o == "move" or o == "attack_move") else position
	path = PackedVector2Array()
	path_t = 0.0
	target = null if o == "move" else target


func _ready() -> void:
	add_to_group("combatants")
	add_to_group("team%d" % team)
	match layer:
		"air": z_index = 28 if flight == "heli" else 31   # helicopters stay under planes
		"missile": z_index = 40
		"sub": z_index = 9
		_:
			match kind:
				"base": z_index = 5
				"national": z_index = 6
				"structure": z_index = 8
				_: z_index = 12
	retarget_t = randf() * 0.3
	if (kind == "national" or kind == "unit") and def.has("spawns"):
		spawn_t = float(def.get("spawn_every", 30.0)) * randf_range(0.4, 1.0)
	overlay = Overlay.new()
	overlay.owner_c = self
	add_child(overlay)
	build_sprite()
	if kind == "base":
		var fp := FlagPole.new()
		fp.owner_c = self
		fp.position = Vector2(radius * 0.40, -radius * 0.95 - 82.0)
		add_child(fp)
		_flag_pole = fp
	_register_block()


## Buildings are obstacles for vehicle path planning (map_grid.gd), so convoys drive around them instead of into them.
func _register_block() -> void:
	if kind == "unit" or kind == "strategic" or layer != "ground" or def.has("trap"):
		return
	var r := radius * 0.8
	if r < 6.0:
		return
	_blk_pos = position
	_blk_r = r
	_blk_on = true
	MapGrid.block_circle(_blk_pos, _blk_r, true)


func _exit_tree() -> void:
	if _blk_on:
		_blk_on = false
		MapGrid.block_circle(_blk_pos, _blk_r, false)


func build_sprite() -> void:
	if sprite != null:
		sprite.queue_free()
	if shadow != null:
		shadow.queue_free()
		shadow = null
	var tex := SpriteLib.get_texture(str(def.get("sprite", id)), str(def.get("shape", "box")))
	var vis := float(def.get("size", 32)) * GameData.sprite_scale()
	if str(def.get("shape", "")) == "infantry":
		vis *= float(GameData.settings.get("infantry_scale", 1.0))   # bigger soldiers on screen, hit radius unchanged
	var s := vis / maxf(float(tex.get_width()), 1.0)
	_base_scale = Vector2(s, s)
	# the drop shadow is a plain sprite (no per-frame redraw of the whole unit)
	var is_building := kind == "structure" or kind == "national" or kind == "base"
	if domain != "water" and domain != "sub" and not is_trap() and not is_building:   # buildings have no drop shadow
		var air := layer == "air"
		shadow = Sprite2D.new()
		shadow.texture = tex
		shadow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		shadow.scale = _base_scale
		shadow.position = Vector2(9.0, 16.0) if air else Vector2(2.5, 4.0)
		shadow.modulate = Color(0, 0, 0, 0.26 if air else 0.38)
		shadow.rotation = desired_angle if rotates else facing
		add_child(shadow)
	sprite = Sprite2D.new()
	sprite.texture = tex
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	sprite.scale = _base_scale
	_tint = SpriteLib.team_tint(team)
	sprite.modulate = _tint
	_last_mod = Color(-1, -1, -1, -1)
	sprite.rotation = desired_angle if rotates else facing
	add_child(sprite)


func refresh_sprite() -> void:
	build_sprite()
	_drawn_hp = -1.0


func _process(delta: float) -> void:
	if dead:
		return
	if battle != null and battle.prep:
		_prep_tick()
		return
	cooldown_t = maxf(0.0, cooldown_t - delta)
	if domain == "amphib":
		_update_amphib()
	if flash > 0.0:
		flash = maxf(0.0, flash - delta * 4.0)
	if slow_t > 0.0:
		slow_t -= delta
	if buff_t > 0.0:
		buff_t -= delta
	retarget_t -= delta
	if retarget_t <= 0.0:
		retarget_t = 0.22 + randf() * 0.12
		_acquire()
		_compute_push()
	_mover = false
	_act(delta)
	if _phys:
		_post_move(delta)
	_traffic(delta)
	_tick_special(delta)
	_tick_abilities(delta)
	_tick_logistics(delta)
	if sprite != null:
		var mod := _tint.lerp(Color(2, 2, 2), flash * 0.6) if flash > 0.0 else _tint
		if layer == "sub":
			mod.a = 0.6
		if is_trap():
			mod.a = 0.95 if team == 0 else 0.3      # enemy mines are barely visible
		if mod != _last_mod:
			_last_mod = mod
			sprite.modulate = mod
		if rotates:
			if is_fixed_wing():
				sprite.rotation = heading            # the flight model already turns smoothly
				sprite.scale = Vector2(_base_scale.x, _base_scale.y * (1.0 - 0.24 * absf(bank)))
			elif _ship_ready and (domain == "water" or domain == "sub"):
				sprite.rotation = heading             # ships turn through their own heading (see _ship_move)
			else:
				sprite.rotation = lerp_angle(sprite.rotation, desired_angle, minf(1.0, delta * 9.0))
		if _phys and cls == "infantry":
			_infantry_pose(delta)
		if shadow != null:
			shadow.rotation = sprite.rotation
			shadow.scale = sprite.scale
	_tick_ghost(delta)
	_maybe_redraw()


## The pale "damage just taken" part of the health bar drains slowly toward the real value.
func _tick_ghost(delta: float) -> void:
	if ghost_hp < 0.0:
		ghost_hp = hp
	if ghost_hp > hp + 0.5:
		if ghost_wait > 0.0:
			ghost_wait -= delta
			return
		ghost_hp = maxf(hp, ghost_hp - max_hp * 0.30 * delta)
		if overlay != null:
			overlay.queue_redraw()
	elif ghost_hp != hp:
		ghost_hp = hp


## Units only redraw when something visible changed (hp, selection line, wake, ammo pip...), not every frame.
func _maybe_redraw() -> void:
	var off := not online()
	var mv := vel.length_squared() > 1.0
	var mark := mark_t > 0.0
	var am := int(ammo) if ammo_max >= 0.0 else -1
	var redraw_self: bool = flash > 0.0 or off != _drawn_off or mark != _drawn_mark or _drawn_hp < 0.0 \
		or (mv and (selected or domain == "water" or domain == "sub"))
	if redraw_self or hp != _drawn_hp or am != _drawn_ammo:
		_drawn_hp = hp
		_drawn_off = off
		_drawn_mark = mark
		_drawn_ammo = am
		if redraw_self:
			queue_redraw()
		if overlay != null:
			overlay.queue_redraw()


# ------------------------------------------------------------------ helpers

func _speed() -> float:
	return float(def.get("speed", 0)) * _spd_mult


func is_trap() -> bool:
	return kind == "structure" and def.has("trap")


## Weapon range (radar-guided systems reach further while a friendly radar station lives).
func _range() -> float:
	var r := float(def.get("range", 0.0))
	if bool(def.get("radar_boost", false)) and battle.has_capability(team, "radar"):
		r *= 1.3
	if sieged:
		r *= 1.25
	return r


## True for ships, submarines and divers that are currently swimming.
func in_water() -> bool:
	match domain:
		"water", "sub":
			return true
		"amphib":
			return _submerged
	return false


## Distance from here to the nearest water a ship of this draft can sail on (cached).
func coast_dist(dr: int) -> float:
	var now := Time.get_ticks_msec() / 1000.0
	var e: Array = _cd.get(dr, [])
	if e.is_empty() or now - float(e[1]) > (6.0 if _speed() <= 0.0 else 1.5):
		e = [Water.dist_to_water(position, dr), now]
		_cd[dr] = e
	return float(e[0])


## Divers dive when they swim into deep water: they can then only be hit by sonar weapons.
func _update_amphib() -> void:
	var sub_now := Water.kind_at(position) >= 2 and not Water.is_bridge(position)
	if sub_now != _submerged:
		_submerged = sub_now
		layer = "sub" if sub_now else "ground"


## False for powered systems (SAM, interceptors, railguns...) while the power grid is down.
func online() -> bool:
	if bool(def.get("needs_power", false)):
		return battle.has_capability(team, "power")
	return true


# ------------------------------------------------------------------ targeting

func _acquire() -> void:
	if parked:
		target = null
		return
	if _speed() > 0.0 and (not bool(def.get("strafe", false)) or flight == "bomber"):
		_update_goal()
	var rng := _range()
	if rng <= 0.0 or float(def.get("damage", 0.0)) <= 0.0 or not online() or not has_ammo():
		target = null
		return
	var strafe: bool = def.get("strafe", false)
	var bonus := 0.0
	if not strafe and _speed() > 0.0:
		bonus = float(def.get("sight_bonus", 140.0))
	var sight := rng + bonus
	var min_rng := float(def.get("min_range", 0.0))
	var targets: Array = def.get("targets", [])
	var prefer: Array = def.get("prefer", [])
	var water_only: bool = bool(def.get("water_only", false))
	var swimmer: bool = domain == "water" or domain == "sub"
	var walker: bool = domain == "land" and layer == "ground" and _speed() > 0.0
	var indirect: bool = str(def.get("role", "")) == "artillery" or layer == "air"
	var best: Combatant = null
	var best_score := INF
	for n in battle.near_team(1 - team, position, sight + 160.0):
		var c := n as Combatant
		if c == null or c.dead or c.is_queued_for_deletion():
			continue
		if not targets.has(c.layer):
			continue
		if c.is_trap():
			continue                               # buried / hidden: only blasts and sweepers clear them
		if team == 0 and not c.spotted:
			continue                               # fog of war: you cannot shoot what nobody has seen
		var d := position.distance_to(c.position) - c.radius
		if d > sight or d < min_rng:
			continue
		if d > 80.0 and c.layer == "ground" and not indirect and battle.in_smoke(c.position, c.team):
			continue                               # hidden by a smoke screen
		if water_only and not c.in_water():
			continue                           # torpedoes and shore guns only fire at things in the water
		if d > rng:
			if walker and c.in_water():
				continue                       # land units don't chase targets out at sea
			if swimmer and not c.in_water() and c.coast_dist(draft) > rng - 8.0:
				continue                       # inland target that no ship can reach
		var stealth := float(c.def.get("stealth", 0.0))
		if stealth > 0.0 and d > rng * stealth and not battle.is_detected(team, c):
			continue                           # stealth aircraft are only seen up close (or by radar)
		var score := d
		if c.layer == "missile":
			if c.pending >= c.hp:
				continue                       # already doomed by other interceptors
			if c.def.get("nuke", false):
				score *= 0.4                   # nukes first
		else:
			if c.kind == "base":
				score += 60.0                  # prefer units over the capital
			elif c.kind == "national":
				score += 35.0
			if prefer.has(c.cls):
				score *= 0.55
		if score < best_score:
			best_score = score
			best = c
	target = best


func _update_goal() -> void:
	if order == "move" or order == "attack_move":
		goal_pos = order_pos
		return
	if order == "hold":
		goal_pos = position
		return
	if retreating:
		goal_pos = repair_spot
		return
	if resupplying:
		goal_pos = supply_spot
		return
	if order == "board":
		goal_pos = position if board_target == null or not is_instance_valid(board_target) else (board_target.dock_spot(position) if board_target.domain == "water" else board_target.position)
		return
	if is_logistics():
		goal_pos = _fleet_supply_goal() if domain == "water" else _truck_goal()
		return
	if is_transport():
		goal_pos = _transport_goal()
		return
	if bool(def.get("scout", false)):
		goal_pos = _scout_goal()
		return
	if def.has("aura") and bool(def.get("follow", false)):
		goal_pos = _follow_goal()
	elif def.has("heal") and bool(def.get("follow", false)):
		goal_pos = _support_goal()
	elif domain == "water" or domain == "sub":
		goal_pos = battle.naval_goal(team, position, _range(), draft)
	else:
		goal_pos = battle.objective_for(team, position, layer == "ground" and domain == "land" and str(def.get("role", "")) != "artillery")


## Officers: walk with the front-most friendly ground fighters, staying a little behind them.
func _follow_goal() -> Vector2:
	var best: Combatant = null
	var best_v := -INF
	var dirx := 1.0 if team == 0 else -1.0
	for n in get_tree().get_nodes_in_group("team%d" % team):
		var c := n as Combatant
		if c == null or c == self or c.dead or c.is_queued_for_deletion():
			continue
		if c.kind != "unit" or c.layer != "ground" or c.domain != "land" or c._speed() <= 0.0 or c.def.has("aura"):
			continue
		var v := c.position.x * dirx
		if v > best_v:
			best_v = v
			best = c
	if best == null:
		return position
	return best.position - Vector2(dirx * 70.0, 0.0)


## Medics / engineers / repair vehicles: walk to the nearest wounded friend, else the nearest friend.
func _support_goal() -> Vector2:
	var h: Dictionary = def.get("heal", {})
	var cls_list: Array = h.get("cls", [])
	var hurt: Combatant = null
	var hurt_d := INF
	var near: Combatant = null
	var near_d := INF
	for n in get_tree().get_nodes_in_group("team%d" % team):
		var c := n as Combatant
		if c == null or c == self or c.dead or c.is_queued_for_deletion():
			continue
		if c.kind != "unit" or c.def.has("heal") or not cls_list.has(c.cls):
			continue
		var d := position.distance_to(c.position)
		if c.hp < c.max_hp * 0.95 and d < hurt_d:
			hurt_d = d
			hurt = c
		if d < near_d:
			near_d = d
			near = c
	if hurt != null:
		return hurt.position
	if near != null:
		return near.position
	return position


func _compute_push() -> void:
	push = Vector2.ZERO          # replaced by _traffic(): overlap resolution that also works while standing still
	return
	if _speed() <= 0.0:
		return
	for n in battle.near_team(team, position, 180.0):
		var c := n as Combatant
		if c == null or c == self or c.dead or c.layer != layer or c._speed() <= 0.0:
			continue
		var off := position - c.position
		var d := off.length()
		var min_d := (radius + c.radius) * 0.9
		if d < min_d:
			if d < 0.1:
				off = Vector2.from_angle(randf() * TAU)
				d = 1.0
			push += off / d * (min_d - d) * 3.0
	push = push.limit_length(40.0)


# ------------------------------------------------------------------- actions

func _act(delta: float) -> void:
	vel = Vector2.ZERO
	if not online():
		return
	var speed := _speed()
	var rng := _range()
	if _give_up_t > 0.0:
		_give_up_t -= delta
	if is_fixed_wing():
		_fly(delta, speed)
		return
	if order == "board":
		if board_target == null or not is_instance_valid(board_target) or board_target.dead or board_target.free_seats() <= 0:
			board_target = null
			order = "auto" if (team == 1 or (battle != null and battle.stance == "assault")) else "hold"
			return
		var bd := position.distance_to(board_target.position)
		if bd <= radius + board_target.radius + board_target.board_reach():
			board_target.load_passenger(self)
			return
		_move_toward(board_target.dock_spot(position) if board_target.domain == "water" else board_target.position, speed, delta)
		return
	if resupplying and speed > 0.0 and layer != "air":
		if position.distance_to(supply_spot) > 70.0:
			_move_toward(supply_spot, speed, delta)
		return
	if def.get("strafe", false):
		_strafe(delta, speed)
		if target != null and is_instance_valid(target) and not target.dead:
			_try_fire()
		return
	if retreating and speed > 0.0:
		if position.distance_to(repair_spot) > 80.0:
			_move_toward(repair_spot, speed, delta)
		if target != null and is_instance_valid(target) and not target.dead:
			if position.distance_to(target.position) - target.radius <= rng:
				_try_fire()
		return
	if scoot_t > 0.0 and speed > 0.0:
		scoot_t -= delta                    # shoot & scoot: drive away from the firing point, no shooting meanwhile
		_move_toward(position + scoot_dir * 220.0, speed, delta)
		return
	if order == "move" and speed > 0.0:
		if position.distance_to(order_pos) < _arrive_radius(22.0) or _give_up_t > 0.0:
			order = "hold"                      # arrived (or it was circling the point and gives up)
			if drop_set:
				drop_set = false
				unload_all()
		else:
			_move_toward(order_pos, speed, delta, true)
		if target != null and is_instance_valid(target) and not target.dead:
			_try_fire()
		return
	if target != null and is_instance_valid(target) and not target.dead:
		var d := position.distance_to(target.position) - target.radius
		# a vehicle cannot drive into its target: once it touches it, it has arrived (no more circling a building)
		var reach := maxf(rng, radius + 6.0) if _phys else rng
		if d > reach:
			if speed > 0.0 and order != "hold" and _give_up_t <= 0.0:
				_move_toward(target.position, speed, delta)
		else:
			desired_angle = (target.position - position).angle()
			_try_fire()
	elif speed > 0.0:
		target = null
		if order == "hold" or _give_up_t > 0.0:
			return
		if order == "attack_move" and position.distance_to(order_pos) < _arrive_radius(28.0):
			order = "hold"
			return
		if ((def.has("heal") or def.has("aura")) and bool(def.get("follow", false))) or is_logistics() or is_transport():
			if position.distance_to(goal_pos) > 80.0:
				_move_toward(goal_pos, speed, delta)
		else:
			_move_toward(goal_pos, speed, delta)


## Healing / repairing and free-unit production run on their own timers.
func _tick_special(delta: float) -> void:
	if def.has("heal"):
		heal_t -= delta
		if heal_t <= 0.0:
			heal_t = 0.5
			if online():
				_do_heal(0.5)
	if (kind == "national" or kind == "unit") and def.has("spawns"):
		spawn_t -= delta
		if spawn_t <= 0.0:
			spawn_t = float(def.get("spawn_every", 30.0)) * randf_range(0.9, 1.1)
			battle.garrison_spawn(self)
	if def.has("trap"):
		trap_t -= delta
		if trap_t <= 0.0:
			trap_t = 0.15
			_trap_scan(0.15)
	if def.has("aura"):
		aura_t -= delta
		if aura_t <= 0.0:
			aura_t = 0.5
			if online():
				_do_aura()
	if def.has("lays_trap"):
		_tick_lay(delta)
	if def.has("sweeper"):
		sweep_t -= delta
		if sweep_t <= 0.0:
			sweep_t = 0.4
			_do_sweep()


## Officers / observation posts: friends inside the radius fire harder for the next moment.
func _do_aura() -> void:
	var a: Dictionary = def.get("aura", {})
	var rad := float(a.get("radius", 250.0))
	var mult := float(a.get("dmg", 1.2))
	for n in get_tree().get_nodes_in_group("team%d" % team):
		var c := n as Combatant
		if c == null or c.dead or c.layer == "missile" or c.is_queued_for_deletion():
			continue
		if position.distance_to(c.position) <= rad:
			c.buff_m = mult if c.buff_t <= 0.0 else maxf(c.buff_m, mult)
			c.buff_t = 0.8


## Mines and tripwires blow up under enemies; wire and tank traps slow (and cut) them.
func _trap_scan(dt: float) -> void:
	var cfg: Dictionary = def.get("trap", {})
	var enemy := 1 - team
	var slow: Dictionary = cfg.get("slow", {})
	var trig: Array = cfg.get("triggers", [])
	var rad := float(slow.get("radius", cfg.get("radius", 20.0)))
	for n in battle.near_team(enemy, position, rad + 160.0):
		var c := n as Combatant
		if c == null or c.dead or c.kind != "unit" or c.layer == "air" or c.layer == "missile" or c.is_queued_for_deletion():
			continue
		if c.def.has("sweeper"):
			continue                                   # sappers and flail tanks walk over mines safely
		if position.distance_to(c.position) > rad + c.radius * 0.3:
			continue
		if not slow.is_empty():
			if (slow.get("classes", []) as Array).has(c.cls):
				c.slow_m = float(slow.get("mult", 0.4))
				c.slow_t = 0.4
				var dps := float(slow.get("dps", 0.0))
				if dps > 0.0:
					c.take_damage(dps * dt, team)
			continue
		if trig.has(c.cls):
			var vsd: Dictionary = cfg.get("vs", {})
			var lay: Array = cfg.get("layers", ["ground"])
			battle.explode(position, float(cfg.get("splash", 50.0)), float(cfg.get("damage", 100.0)), team,
				lay, 0.5, false, float(cfg.get("pierce", 0.0)), vsd)
			die(-1)
			return


## Sappers / minelayers drop a free mine now and then while they move through contested ground.
func _tick_lay(delta: float) -> void:
	lay_t -= delta
	if lay_t > 0.0 or vel.length_squared() < 4.0 or dead:
		return
	lay_t = float(def.get("lay_every", 12.0)) * randf_range(0.9, 1.2)
	var tid := str(def.get("lays_trap", ""))
	var td: Dictionary = GameData.def_for(team, "structure", tid)
	if td.is_empty() or battle.trap_count(team) >= int(GameData.settings.get("trap_cap", 90)):
		return
	if position.distance_to(battle.base_pos(team)) < 450.0:
		return                                         # keep our own roads clear
	var wet := str(td.get("domain", "land")) == "water"
	if wet != (Water.kind_at(position) >= 1) or Water.is_bridge(position):
		return
	battle.spawn_entity("structure", tid, team, position)


## Safely defuses enemy mines and traps around this unit.
func _do_sweep() -> void:
	var rad := float(def.get("sweeper", 100.0))
	for n in battle.near_team(1 - team, position, rad + 60.0):
		var c := n as Combatant
		if c == null or c.dead or not c.is_trap() or c.is_queued_for_deletion():
			continue
		if position.distance_to(c.position) <= rad:
			battle.spawn_explosion(c.position, 10.0, false, 0.2)
			c.die(-1)


func _do_heal(dt: float) -> void:
	var h: Dictionary = def.get("heal", {})
	var amount := float(h.get("rate", 10.0)) * dt
	var rad := float(h.get("radius", 100.0))
	var cls_list: Array = h.get("cls", [])
	for n in get_tree().get_nodes_in_group("team%d" % team):
		var c := n as Combatant
		if c == null or c == self or c.dead or c.is_queued_for_deletion():
			continue
		if c.layer == "missile" or c.hp >= c.max_hp or not cls_list.has(c.cls):
			continue
		if position.distance_to(c.position) > rad + c.radius:
			continue
		c.hp = minf(c.max_hp, c.hp + amount)


func _move_toward(pos: Vector2, speed: float, delta: float, brake: bool = false) -> void:
	var goal := _steer(pos, delta)
	var dir := goal - position
	if dir.length() < 2.0:
		return
	if domain == "water" or domain == "sub":
		_ship_move(goal, speed, delta)
		return
	if _phys:
		_mover = true
		_drive(dir, speed, delta, pos if brake else Vector2(-99999.0, -99999.0))
		return
	dir = dir.normalized()
	desired_angle = dir.angle()
	vel = dir * speed * _terrain_speed() * (slow_m if slow_t > 0.0 else 1.0) + push
	_apply_move(vel * delta)


# ------------------------------------------------------------ v10: movement physics

## Vehicles accelerate, brake and steer with a limited turn rate (tracked ones pivot on the spot, wheeled ones need
## room to swing round); soldiers jog, tire, bound when an enemy is close and set heavy weapons up before firing.
func _drive(dir: Vector2, top: float, delta: float, brake_to: Vector2) -> void:
	var foot := cls == "infantry"
	if _idle_t > 0.35 and fwd < 4.0 and sprite != null and rotates:
		hull = sprite.rotation              # start turning from wherever it was aiming
		_orb_best = INF
		_orb_acc = 0.0
	var gd := dir.length()
	if _esc_t > 0.0:
		_esc_t -= delta                     # stuck on something: steer away from it for a moment
		dir = _esc_dir * 120.0
		gd = 120.0
	var want := dir.angle()
	var err := angle_difference(hull, want)
	var aerr := absf(err)
	var spd := top * _terrain_speed() * (slow_m if slow_t > 0.0 else 1.0)
	var pivot := float(_mp.get("pivot", 0.0))
	var turn := float(_mp.get("turn", 1.5))
	# A wheeled vehicle closer to its aim point than its turning circle would orbit it forever.
	# It swings round almost on the spot instead (a three-point turn) and then drives straight at it.
	var swing := false
	if not foot and pivot <= 0.0:
		var r_turn := maxf(top * 0.6, 20.0) / maxf(turn, 0.2)
		swing = (gd < r_turn * 2.2 and aerr > 0.7) or (_esc_t > 0.0 and aerr > 0.5)
	if foot:
		spd *= _gait_mult(delta)
		spd *= clampf(1.0 - (aerr - 1.4) / 1.8, 0.4, 1.0)
	elif pivot > 0.0:
		spd *= clampf(1.0 - (aerr - 0.4) / 0.9, 0.0, 1.0)       # turn on the spot first
	else:
		spd *= clampf(1.0 - (aerr - 0.3) / 1.5, 0.25, 1.0)      # creep round in an arc
		if swing:
			spd = minf(spd, top * 0.12)
	var dec := top / maxf(float(_mp.get("brake", 1.0)), 0.05)
	if brake_to.x > -90000.0:
		var dist := position.distance_to(brake_to)
		spd = minf(spd, maxf(sqrt(2.0 * dec * maxf(dist - 16.0, 0.0)), top * 0.15))
	var acc := top / maxf(float(_mp.get("accel", 2.0)), 0.05)
	if fwd < spd:
		fwd = minf(spd, fwd + acc * delta)
	else:
		fwd = maxf(spd, fwd - dec * delta)
	var sp_frac := clampf(fwd / maxf(top, 1.0), 0.0, 1.0)
	var rate := turn * clampf(sp_frac * 3.5, 0.0, 1.0)          # a wheeled vehicle can only steer while rolling
	if pivot > 0.0:
		rate = lerpf(pivot, turn, sp_frac)
	elif swing:
		rate = maxf(rate, turn * 0.5)
	var dh := clampf(err, -rate * delta, rate * delta)
	hull = wrapf(hull + dh, -PI, PI)
	desired_angle = hull
	# anti-orbit watchdog: more than a turn and a quarter of steering without getting any closer = give up the chase
	if not foot and _esc_t <= 0.0:
		if gd < _orb_best - 6.0 or gd > _orb_best + 140.0:
			_orb_best = gd
			_orb_acc = 0.0
		else:
			_orb_acc += absf(dh)
			if _orb_acc > TAU * 1.25:
				_orb_acc = 0.0
				_orb_best = INF
				_give_up_t = 3.0
				path_t = 0.0
	var v := Vector2.from_angle(hull) * fwd
	if foot and not _sprint_hot():
		# nobody walks a laser-straight line: a slow personal weave
		var wv := sin(float(Time.get_ticks_msec()) * 0.0009 + float(get_instance_id() % 97)) * fwd * 0.07
		v += Vector2.from_angle(hull + PI * 0.5) * wv
	vel = v + push
	_apply_move(vel * delta)


## Direction away from whatever a jammed vehicle is pressed against (buildings, other vehicles), turned a little
## to alternating sides so that repeated attempts do not retry the same spot.
func _escape_dir() -> Vector2:
	var away := Vector2.ZERO
	for cn in _nb:
		if not is_instance_valid(cn):
			continue
		var c := cn as Combatant
		if c == null or c.dead:
			continue
		var off := position - c.position
		var d := off.length()
		if d < radius + c.radius + 50.0:
			away += off / maxf(d, 1.0) * (1.0 + 60.0 / maxf(d, 20.0))
	if away.length() < 0.1:
		away = -Vector2.from_angle(hull)
	_esc_flip = -_esc_flip
	return away.normalized().rotated(0.55 * _esc_flip)


## Speed factor of a soldier: walk, tactical sprint when no enemy is near, bound under fire, winded when tired.
func _gait_mult(delta: float) -> float:
	var run_k := float(def.get("run_mult", 1.12 if Motion.HEAVY_FOOT.has(str(def.get("archetype", id))) else 1.3))
	if _sprint_hot():
		stamina = minf(1.0, stamina + delta * 0.10)
		return 0.64 * pace_k                    # bounding / crouched advance
	if _winded:
		stamina = minf(1.0, stamina + delta * 0.07)
		if stamina > 0.45:
			_winded = false
		return 0.8 * pace_k
	stamina = maxf(0.0, stamina - delta * 0.085)
	if stamina <= 0.04:
		_winded = true
	return run_k * pace_k


## True while the soldier is "in contact": an enemy within about twice weapon range, or it was just hit / suppressed.
func _sprint_hot() -> bool:
	if flash > 0.0 or slow_t > 0.0:
		return true
	if target != null and is_instance_valid(target) and not target.dead:
		return position.distance_to(target.position) - target.radius < maxf(_range() * 1.9, 210.0)
	return false


## Called every frame for physics units after _act(): a unit that was not told to move rolls to a stop instead of halting dead.
func _post_move(delta: float) -> void:
	if _mover:
		_idle_t = 0.0
		_still = 0.0
		return
	_idle_t += delta
	_esc_t = 0.0
	if fwd > 0.0:
		var top := maxf(_speed(), 1.0)
		fwd = maxf(0.0, fwd - top / maxf(float(_mp.get("brake", 1.0)), 0.05) * delta)
		if fwd < 1.5:
			fwd = 0.0
		else:
			vel = Vector2.from_angle(hull) * fwd
			_apply_move(vel * delta, false)
	if fwd <= 0.0:
		_still += delta
		if cls == "infantry" and not _winded:
			stamina = minf(1.0, stamina + delta * 0.16)
	else:
		_still = 0.0


## Soldiers bob while they run, drop to a crouch / prone when they stand and fight, and lean into a sprint.
func _infantry_pose(delta: float) -> void:
	var top := maxf(_speed(), 1.0)
	var s := 1.0
	if fwd > 4.0:
		gait += fwd * delta * 0.17
		s = 1.0 + sin(gait) * 0.045 * clampf(fwd / top, 0.0, 1.4)
		if not _winded and fwd > top * 0.9 and not _sprint_hot():
			s += 0.03
	elif _still > 0.9 and (target != null or dug_in):
		s = 0.88                                 # kneeling / prone behind the sights
	_pose = lerpf(_pose, s, minf(1.0, delta * 9.0))
	sprite.scale = _base_scale * _pose


## 0 = head straight for the goal. Otherwise the path level for Water.find_path():
## 1-3 ships by draft, 4 vehicles (rivers need bridges), 5 infantry (can wade rivers, not the sea).
func _path_level() -> int:
	if domain == "water" or domain == "sub":
		return draft
	if domain == "amphib" or layer == "air" or _speed() <= 0.0:
		return 0
	if cls == "infantry":
		return 5
	return 6 if amphib_veh else 4


## The point to head for right now: the goal itself, or the next waypoint of a detour / sea route.
func _steer(goal: Vector2, delta: float) -> Vector2:
	var level := _path_level()
	if level == 0:
		return goal
	path_t -= delta
	if path_t <= 0.0 or path_goal.distance_to(goal) > 90.0:
		path_t = randf_range(3.5, 5.0)
		path_goal = goal
		path_i = 0
		path = PackedVector2Array()
		if level <= 3 or not Water.line_clear(position, goal, level):
			path = Water.find_path(position, goal, level)
		# convoys: long trips take the roads when that is clearly faster than driving cross-country
		if level >= 4 and road_mult > 1.3 and position.distance_to(goal) > 520.0:
			var rp := RoadNet.route(position, goal, road_mult / maxf(off_mult, 0.1))
			if rp.size() > 1:
				path = _road_path(rp, goal)
	if path.size() == 0:
		return goal
	var last := path.size() - 1
	var tol := 20.0
	if domain == "water" or domain == "sub":
		tol = maxf(20.0, radius * 0.9)          # big ships cannot hit a waypoint exactly: cut the corner
	elif _phys and cls != "infantry":
		# vehicles cannot hit a 20 px waypoint with a wide turning circle (they would orbit it): accept a wider ring
		var r_t := maxf(_speed() * 0.6, 20.0) / maxf(float(_mp.get("turn", 1.5)), 0.2)
		tol = clampf(radius * 0.7 + (r_t * 0.35 if float(_mp.get("pivot", 0.0)) <= 0.0 else 0.0), 20.0, 64.0)
	while path_i < last and (position.distance_to(path[path_i]) < tol or (level >= 4 and _wp_passed(path_i))):
		path_i += 1
	if level >= 4 and path_i >= last and position.distance_to(path[last]) < maxf(tol, 20.0):
		return goal
	return path[path_i]


## True when the unit has already driven past waypoint i (it is behind the line of travel): skip it.
func _wp_passed(i: int) -> bool:
	if i <= 0 or i >= path.size():
		return false
	var wp: Vector2 = path[i]
	var seg: Vector2 = wp - path[i - 1]
	if seg.length_squared() < 1.0:
		return false
	return (wp - position).dot(seg) < 0.0 and position.distance_to(wp) < 110.0


## Cross-country leg to the first road node, the road itself, then the cross-country leg to the goal.
func _road_path(rp: PackedVector2Array, goal: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	var first: Vector2 = rp[0]
	if not Water.line_clear(position, first, 4):
		out.append_array(Water.find_path(position, first, 4))
	out.append_array(rp)
	var last: Vector2 = rp[rp.size() - 1]
	if not Water.line_clear(last, goal, 4):
		out.append_array(Water.find_path(last, goal, 4))
	return out


func _terrain_speed() -> float:
	match domain:
		"land":
			if layer == "air":
				return 1.0
			var tm := Water.speed_mult(position, cls == "infantry" or amphib_veh)
			if cls == "infantry":
				tm *= MapGrid.foot_mult(position)          # forests slow soldiers down
			if RoadNet.on_road(position):
				return tm * road_mult
			return tm * off_mult
		"amphib":
			return float(def.get("swim_mult", 1.0)) if Water.kind_at(position) >= 1 else 1.0
	return 1.0


func _can_stand(p: Vector2) -> bool:
	match domain:
		"water", "sub":
			return Water.kind_at(p) >= draft
		"amphib":
			return true
	if layer == "air":
		return true
	return Water.land_ok(p, cls == "infantry" or amphib_veh) and MapGrid.walk_ok(p, cls == "infantry", radius)


## Moves by `step`, sliding along shores and river banks instead of entering forbidden terrain.
func _apply_move(step: Vector2, track: bool = true) -> void:
	var before := position
	var np := position + step
	if not _can_stand(position) or _can_stand(np):
		position = np
	elif _can_stand(Vector2(np.x, position.y)):
		position = Vector2(np.x, position.y)
	elif _can_stand(Vector2(position.x, np.y)):
		position = Vector2(position.x, np.y)
	_clamp_to_field()
	if track:
		var want := step.length()
		var dt := get_process_delta_time()
		_esc_cd = maxf(0.0, _esc_cd - dt)
		if want > 0.01 and position.distance_to(before) < want * 0.3:
			jam_t += dt
			if jam_t > 0.9 and _phys and cls != "infantry" and _esc_t <= 0.0 and _esc_cd <= 0.0:
				_esc_t = 1.1                    # stuck on a building / tree line / other vehicle: back off and re-plan
				_esc_cd = 2.5
				_esc_dir = _escape_dir()
				path_t = 0.0
		else:
			jam_t = maxf(0.0, jam_t - dt * 2.0)


## Radius around an order point that counts as "arrived": bigger for big hulls, and much bigger while the
## unit has been jammed against its neighbours for a while (so a column does not shove forever at one spot).
func _arrive_radius(base: float) -> float:
	var r := base + radius * (0.9 if (domain == "water" or domain == "sub") else 0.5)
	if jam_t > 1.2:
		r = maxf(r, 150.0 + radius * 2.0)
	return r


# ------------------------------------------------------------ traffic (units never stack)

## 1 = land unit that walks / drives, 2 = ship or submarine, 0 = does not take part.
func _traffic_kind() -> int:
	if kind != "unit" or parked or _speed() <= 0.0:
		return 0
	if domain == "water" or domain == "sub":
		return 2
	if layer == "ground" and domain == "land":
		return 1
	return 0


func _refresh_traffic() -> void:
	_nb.clear()
	var tk := _traffic_kind()
	for t in 2:
		for n in battle.near_team(t, position, radius + 260.0):
			var c := n as Combatant
			if c == null or c == self or c.dead or c.parked or c.is_queued_for_deletion():
				continue
			if tk == 1:
				if c.layer != "ground" or c.domain != "land" or c.kind == "strategic":
					continue
				if c.kind == "structure" and c.def.has("trap"):
					continue              # mines / wire / dragon's teeth are driven over (they slow, not block)
			else:
				if c.kind != "unit" or c.domain != domain:
					continue
			_nb.append(c)


## Keeps units from sitting on top of each other (every team, every order, also while standing still) and
## keeps vehicles out of buildings. Heavier hulls give way less; units that are parked hold their ground.
func _traffic(delta: float) -> void:
	var tk := _traffic_kind()
	if tk == 0 or battle == null:
		return
	if tk == 2:
		_ship_coast(delta)
	_nb_t -= delta
	if _nb_t <= 0.0:
		_nb_t = 0.16 + randf() * 0.1
		_refresh_traffic()
	if _nb.is_empty():
		return
	var soft := Vector2.ZERO
	var hardv := Vector2.ZERO
	var moving := vel.length_squared() > 4.0
	var my_m := maxf(radius * radius, 1.0)
	if not moving:
		my_m *= 2.5
	var relax := minf(1.0, delta * 9.0)
	for cn in _nb:
		if not is_instance_valid(cn):
			continue
		var c := cn as Combatant
		if c == null or c.dead:
			continue
		if board_target == c or c.board_target == self:
			continue
		var off: Vector2 = position - c.position
		var d := off.length()
		var building: bool = c.kind != "unit"
		var min_d: float
		if building:
			if cls == "infantry":
				continue                  # soldiers walk through / past buildings
			min_d = radius + c.radius * 0.8
		else:
			min_d = (radius + c.radius) * 0.92
		if d >= min_d:
			continue
		if d < 0.05:
			off = Vector2.from_angle(float(get_instance_id() % 628) / 100.0)
			d = 1.0
		var n := off / d
		var over := min_d - d
		if building:
			hardv += n * over
			if moving:
				var tang := n.orthogonal()
				var side := 1.0 if vel.dot(tang) >= 0.0 else -1.0
				hardv += tang * side * minf(over, 14.0) * 0.5
		else:
			var other_m := maxf(c.radius * c.radius, 1.0)
			if c.vel.length_squared() < 4.0:
				other_m *= 2.5
			soft += n * over * (other_m / (my_m + other_m)) * relax
	if soft.length() > 70.0 * delta:
		soft = soft.normalized() * 70.0 * delta
	var adj := soft + hardv
	if adj.length_squared() > 0.0004:
		_apply_move(adj, false)


## Ships: heading, speed and turn rate are real. A carrier needs a wide arc and a long run to turn or stop.
func _ship_turn_rate() -> float:
	var hull := maxf(float(def.get("size", 60)) * GameData.sprite_scale(), 30.0)
	var trate := float(def.get("turn_rate", 0.0))       # optional data override (radians per second at full speed)
	if trate <= 0.0:
		trate = clampf(1.8 * pow(40.0 / hull, 0.8), 0.14, 2.2)
	return trate


func _ship_accel_time() -> float:
	var hull := maxf(float(def.get("size", 60)) * GameData.sprite_scale(), 30.0)
	return float(def.get("accel_time", clampf(hull / 40.0, 1.2, 14.0)))


func _ship_init() -> void:
	_ship_ready = true
	fspeed = 0.0
	heading = sprite.rotation if sprite != null else desired_angle


func _ship_move(goal: Vector2, speed: float, delta: float) -> void:
	if not _ship_ready:
		_ship_init()
	_ship_moved = true
	var vmax := maxf(speed * _terrain_speed() * (slow_m if slow_t > 0.0 else 1.0), 1.0)
	var to_goal := goal - position
	var err := angle_difference(heading, to_goal.angle())
	var frac := clampf(fspeed / vmax, 0.0, 1.0)
	var rate := _ship_turn_rate() * (0.35 + 0.65 * frac)
	heading = wrapf(heading + clampf(err, -rate * delta, rate * delta), -PI, PI)
	# target speed: slow while pointing the wrong way, brake in time for the destination
	var aligned := maxf(0.0, cos(err))
	var target_v := vmax * lerpf(0.25, 1.0, aligned)
	var acc := vmax / _ship_accel_time()
	var stop_d := fspeed * fspeed / (2.0 * acc * 1.3) + radius * 0.3
	if to_goal.length() < stop_d and order == "move":
		target_v = 0.0
	if fspeed < target_v:
		fspeed = minf(target_v, fspeed + acc * delta)
	else:
		fspeed = maxf(target_v, fspeed - acc * 1.3 * delta)
	desired_angle = heading
	vel = Vector2.from_angle(heading) * fspeed
	var before := position
	_apply_move(vel * delta)
	if fspeed > 1.0 and position.distance_to(before) < fspeed * delta * 0.3:
		fspeed *= 1.0 - minf(1.0, delta * 2.0)          # scraping a shore: lose way


## A ship that was not steered this frame keeps gliding and slows down gradually instead of stopping dead.
func _ship_coast(delta: float) -> void:
	if _ship_moved:
		_ship_moved = false
		return
	if not _ship_ready or fspeed < 0.5:
		fspeed = 0.0
		return
	var vmax := maxf(_speed(), 1.0)
	fspeed = maxf(0.0, fspeed - vmax / _ship_accel_time() * 1.6 * delta)
	vel = Vector2.from_angle(heading) * fspeed
	_apply_move(vel * delta, false)


func _strafe(delta: float, speed: float) -> void:
	var toward := 1.0 if team == 0 else -1.0
	var dirx := strafe_dir * toward
	vel = Vector2(dirx * speed, 0.0)
	position.x += dirx * speed * delta
	position.y = move_toward(position.y, lane_y, 55.0 * delta)
	desired_angle = 0.0 if dirx > 0.0 else PI
	var x := position.x
	var enemy_edge := float(battle.W) + 90.0 if team == 0 else -90.0
	var home_edge := 90.0 if team == 0 else float(battle.W) - 90.0
	if strafe_dir > 0.0 and ((team == 0 and x > enemy_edge) or (team == 1 and x < enemy_edge)):
		strafe_dir = -1.0
		lane_y = battle.pick_bombing_lane(team)
	elif strafe_dir < 0.0 and ((team == 0 and x < home_edge) or (team == 1 and x > home_edge)):
		strafe_dir = 1.0
		lane_y = battle.pick_bombing_lane(team)


func _clamp_to_field() -> void:
	position.x = clampf(position.x, 12.0, float(battle.W) - 12.0)
	if layer == "air" or domain != "land":
		position.y = clampf(position.y, float(Water.Y_MIN) + 10.0, float(Water.Y_MAX) - 10.0)
	else:
		position.y = clampf(position.y, battle.FIELD_TOP + 10.0, battle.FIELD_BOTTOM - 10.0)


func _try_fire() -> void:
	if cooldown_t > 0.0 or target == null:
		return
	var d := position.distance_to(target.position) - target.radius
	if d > _range() + 4.0:
		return
	if _phys:
		if _halt_fire and fwd > maxf(_speed() * 0.22, 6.0):
			return                                   # no gun stabiliser / heavy launcher: has to stop to shoot
		if _setup_need > 0.0 and _still < _setup_need:
			return                                   # machine guns, mortars, snipers: weapon not set up yet
	if ammo_max >= 0.0:
		if ammo < 1.0:
			return
		ammo -= 1.0
	cooldown_t = float(def.get("cooldown", 1.0)) * randf_range(0.95, 1.08)
	reveal_t = 2.5
	if target.cls == "infantry" and (abilities.has("suppress") or bool(def.get("suppress", false))):
		target.slow_m = 0.5
		target.slow_t = 0.9
	if bool(def.get("kamikaze", false)):
		_kamikaze()
		return
	if not def.get("strafe", false) and not is_fixed_wing() and not (_phys and cls != "infantry" and fwd > 8.0):
		desired_angle = (target.position - position).angle()      # a driving vehicle keeps its hull on course (turret implied)
	var away := (position - target.position).normalized()
	battle.fire_projectile(self, target)
	if abilities.has("shoot_scoot"):
		_scoot_n += 1
		if _scoot_n >= (1 if str(def.get("archetype", id)) == "mlrs" else 3) and (team == 1 or order == "auto" or order == "attack_move"):
			_scoot_n = 0
			scoot_t = 3.2
			scoot_dir = away


func _kamikaze() -> void:
	var vsd: Dictionary = def.get("vs", {})
	battle.explode(position, float(def.get("splash", 50.0)), float(def.get("damage", 100.0)), team,
		["ground"], 0.5, false, float(def.get("pierce", 0.0)), vsd)
	die(-1)


# ---------------------------------------------------------- v6: facing, abilities, scouting

func can_rotate() -> bool:
	return not rotates and kind != "unit" and kind != "base" and kind != "strategic" and not is_trap()


func set_facing(a: float) -> void:
	facing = wrapf(a, -PI, PI)
	if sprite != null and not rotates:
		sprite.rotation = facing
	queue_redraw()


## While the preparation phase runs the world is frozen: only keep the picture up to date.
func _prep_tick() -> void:
	if sprite != null:
		sprite.modulate = SpriteLib.team_tint(team)
		if not rotates:
			sprite.rotation = facing
		else:
			sprite.rotation = lerp_angle(sprite.rotation, desired_angle, 0.5)
	_maybe_redraw()


func can_use(id: String) -> bool:
	if dead or not abilities.has(id) or not Abilities.is_active(id):
		return false
	if id == "unload" and passengers.is_empty():
		return false
	if id == "drop_crate" and supply < float(GameData.logi("airdrop", "crate_min", 150.0)):
		return false
	return float(ab_cd.get(id, 0.0)) <= 0.0


## The first active ability this unit has (what the Z key triggers).
func primary_active() -> String:
	for a in abilities:
		if Abilities.is_active(str(a)):
			return str(a)
	return ""


func use_ability(id: String) -> bool:
	if not can_use(id):
		return false
	match id:
		"smoke":
			battle.add_smoke(position, team, float(def.get("smoke_radius", 105.0)))
			if team == 0:
				Sfx.play("smoke", -6.0, 0.3)
				Radio.say("smoke", {"unit": self})
		"fortify":
			var nd: Dictionary = GameData.def_for(team, "structure", "sandbag_nest")
			if nd.is_empty():
				return false
			var p := position + Vector2.from_angle(desired_angle) * (radius + 26.0)
			if not battle.can_place_structure(p, float(nd.get("size", 36)) * 0.34 * GameData.sprite_scale()):
				return false
			if battle.unit_count(team, true) >= int(GameData.settings.get("structure_cap", 30)):
				return false
			var n: Combatant = battle.spawn_entity("structure", "sandbag_nest", team, p)
			if n == null:
				return false
			if team == 0:
				Sfx.play("dig", -6.0, 0.2)
				Radio.say("fortify", {"unit": self})
		"unload":
			if passengers.is_empty():
				return false
			if is_fixed_wing():
				if parked or fl_mode == "takeoff":
					return false
				drop_zone = position
				drop_active = true
				_begin_drop()
			elif unload_all() <= 0:
				return false
		"drop_crate":
			var amt := minf(supply, float(GameData.logi("airdrop", "crate_supply", 250.0)))
			if is_fixed_wing():
				if parked or fl_mode == "takeoff":
					return false
				supply -= amt
				battle.launch_airdrop(self, "crate", {"supply": amt}, position)
			else:
				var cp: Vector2 = battle.safe_landing(position + Vector2.from_angle(desired_angle) * (radius + 26.0))
				if cp.x < -1000.0:
					if team == 0 and battle.hud != null:
						battle.hud.toast("No dry ground to leave a crate here")
					return false
				supply -= amt
				battle.land_crate(team, cp, amt)
				if team == 0:
					Sfx.play("deploy", -8.0, 0.1)
		_:
			return false
	ab_cd[id] = float(Abilities.INFO[id].get("cd", 20.0))
	return true


func _tick_abilities(delta: float) -> void:
	if reveal_t > 0.0:
		reveal_t -= delta
	if aps_t > 0.0:
		aps_t -= delta
	if mark_t > 0.0:
		mark_t -= delta
	if scout_wp_t > 0.0:
		scout_wp_t -= delta
	if abilities.is_empty():
		return
	for k in ab_cd.keys():
		ab_cd[k] = maxf(0.0, float(ab_cd[k]) - delta)
	if vel.length_squared() < 1.0:
		still_t += delta
	else:
		still_t = 0.0
	var want_dig := (abilities.has("dig_in") or abilities.has("hull_down")) and still_t >= 2.5
	if want_dig != dug_in:
		dug_in = want_dig
		queue_redraw()
	var want_siege := abilities.has("siege") and still_t >= 3.0
	if want_siege != sieged:
		sieged = want_siege
		queue_redraw()
	ab_t -= delta
	if ab_t > 0.0:
		return
	ab_t = 0.5
	_scan_abilities()


func _scan_abilities() -> void:
	# smoke: pop it when hurt and in a fight (the player can also press Z)
	if abilities.has("smoke") and target != null and hp < max_hp * 0.55 and can_use("smoke"):
		use_ability("smoke")
	# engineers on the enemy side fortify automatically
	if team == 1 and abilities.has("fortify") and can_use("fortify") and target == null and vel.length_squared() < 1.0:
		var ne: Array = battle.near_team(0, position, 600.0)
		if not ne.is_empty():
			use_ability("fortify")
	# designate: paint the nearest enemies
	if abilities.has("designate") and online():
		var rad := float(def.get("mark_radius", 0.0))
		if rad <= 0.0:
			rad = vision * 0.65 if bool(def.get("scout", false)) else minf(maxf(_range(), 0.0), 320.0)
		if rad <= 0.0:
			rad = vision * 0.5
		var painted := 0
		for n in battle.near_team(1 - team, position, rad):
			var c := n as Combatant
			if c == null or c.dead or c.layer == "missile" or c.is_trap() or c.kind == "base":
				continue
			if position.distance_to(c.position) > rad:
				continue
			c.mark_t = 2.2
			painted += 1
			if painted >= 3:
				break
	# withdraw: fall back when badly hurt, get repaired, return
	if abilities.has("withdraw") and kind == "unit":
		if not retreating:
			if hp < max_hp * 0.28 and (team == 1 or order == "auto"):
				var spot: Vector2 = battle.repair_spot_for(self)
				if spot.distance_to(position) > 120.0:
					retreating = true
					repair_spot = spot
					target = null
					if overlay != null:
						overlay.queue_redraw()
					if team == 0:
						Radio.say("retreat", {"unit": self})
		else:
			if position.distance_to(repair_spot) < 170.0:
				hp = minf(max_hp, hp + max_hp * 0.07)
				if hp >= max_hp * 0.85:
					retreating = false
					if team == 0:
						Radio.say("repaired", {"unit": self})
					if overlay != null:
						overlay.queue_redraw()
			elif hp >= max_hp * 0.85:
				retreating = false


## Scouts roam the enemy half of the map on their own (patrol points ahead of the army).
func _scout_goal() -> Vector2:
	if scout_wp == Vector2.ZERO or position.distance_to(scout_wp) < maxf(80.0, float(def.get("turn_radius", 0.0)) * 1.15) or scout_wp_t <= 0.0:
		scout_wp = battle.next_scout_waypoint(team, position)
		scout_wp_t = 30.0
	return scout_wp


# ------------------------------------------------------------------ v7: ammo, supply, transport, drive

func _derive_drive() -> String:
	if def.has("drive"):
		return str(def["drive"])
	if layer == "air":
		return "air"
	if domain == "water" or domain == "sub":
		return "ship"
	if cls == "infantry" or domain == "amphib":
		return "foot"
	return "tracked"


func has_ammo() -> bool:
	return ammo_max < 0.0 or ammo >= 1.0


func ammo_frac() -> float:
	if ammo_max <= 0.0:
		return 1.0
	return clampf(ammo / ammo_max, 0.0, 1.0)


func is_logistics() -> bool:
	return kind == "unit" and str(def.get("role", "")) == "logistics"


func is_transport() -> bool:
	return kind == "unit" and str(def.get("role", "")) == "transport"


func speed_known() -> bool:
	return _speed() > 0.0


func road_speed() -> float:
	return _speed() * road_mult


func off_speed() -> float:
	return _speed() * off_mult


func is_fixed_wing() -> bool:
	return layer == "air" and flight != "" and flight != "heli"


func free_seats() -> int:
	return maxi(0, seats - passengers.size())


func supply_radius() -> float:
	var sp: Variant = def.get("supply", null)
	if typeof(sp) == TYPE_DICTIONARY:
		var spd: Dictionary = sp
		return float(spd.get("radius", 250.0))
	if supply_max > 0.0:
		return float(def.get("supply_radius", 160.0))
	return 0.0


func supply_rate() -> float:
	var sp: Variant = def.get("supply", null)
	if typeof(sp) == TYPE_DICTIONARY:
		var spd: Dictionary = sp
		return float(spd.get("rate", 0.07))
	return float(GameData.logi("ammo", "reload_rate", 0.07))


func can_supply() -> bool:
	if dead or is_queued_for_deletion() or parked:
		return false
	if def.has("supply"):
		return online()
	return supply_max > 0.0 and supply >= 1.0


## True for buildings / carriers that restock and rearm (not supply trucks).
func is_depot() -> bool:
	return def.has("supply") and supply_max <= 0.0


func order_board(t: Combatant) -> void:
	if not can_take_orders() or cls != "infantry" or t == null or t == self:
		return
	order = "board"
	board_target = t
	retreating = false
	resupplying = false
	path = PackedVector2Array()
	path_t = 0.0
	target = null


func load_passenger(c: Combatant) -> bool:
	if c == null or c.dead or free_seats() <= 0 or c.kind != "unit" or c.cls != "infantry":
		return false
	passengers.append({"id": c.id, "hp": c.hp, "ammo": c.ammo, "wpn": c.weapon_id})
	_pf_n = -1
	cargo_loaded = true
	c.silent_remove()
	if overlay != null:
		overlay.queue_redraw()
	if team == 0:
		Sfx.play("click", -9.0, 0.05)
	return true


## How close (beyond the two hulls) infantry must get to climb aboard. Boats board from the beach.
func board_reach() -> float:
	var dflt := float(GameData.logi("transport", "ship_board_range", 120.0)) if domain == "water" else float(GameData.logi("transport", "board_range", 26.0))
	return float(def.get("board_range", dflt))


## The land point infantry walk to when boarding a boat (nearest shore, refreshed once in a while).
func dock_spot(from: Vector2) -> Vector2:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _dock_t > 1.5 or _dock.x < -1000.0:
		_dock_t = now
		_dock = battle.landing_spot(position, 320.0)
	if _dock.x < -1000.0:
		return position
	return _dock


## Removes a unit without death effects (it boarded a vehicle).
func silent_remove() -> void:
	if dead:
		return
	dead = true
	selected = false
	queue_free()


## Puts every passenger on the ground around the vehicle (boats and helicopters over water put them on the nearest shore).
## Returns how many got out.
func unload_all() -> int:
	if passengers.is_empty() or battle == null:
		return 0
	var cap := int(GameData.settings.get("unit_cap", 90))
	var remaining: Array = []
	var n := 0
	var wet := domain == "water" or domain == "sub" or (Water.kind_at(position) >= 2 and not Water.is_bridge(position))
	var shore := Vector2(-9999.0, -9999.0)
	if wet:
		shore = battle.landing_spot(position, float(GameData.logi("transport", "landing_search", 480.0)))
		if shore.x < -1000.0:
			if team == 0 and battle.hud != null:
				battle.hud.toast("No shore in reach: cannot land the troops here")
			return 0
	for p in passengers:
		var pd: Dictionary = p
		if battle.unit_count(team, false) >= cap:
			remaining.append(pd)
			continue
		var spot := position + Vector2.from_angle(randf() * TAU) * (radius + 16.0 + randf() * 12.0)
		if wet:
			spot = shore + Vector2.from_angle(randf() * TAU) * (8.0 + randf() * 36.0)
		spot = battle.safe_landing(spot)
		if spot.x < -1000.0:
			remaining.append(pd)
			continue
		var u: Combatant = battle.spawn_entity("unit", str(pd.get("id", "rifleman")), team, spot)
		if u == null:
			remaining.append(pd)
			continue
		u.restore_from_passenger(pd)
		u.board_cd = 6.0
		n += 1
	passengers = remaining
	_pf_n = -1
	cargo_loaded = not passengers.is_empty()
	if n > 0 and team == 0:
		Radio.say("dropoff", {"unit": self})
	if overlay != null:
		overlay.queue_redraw()
	return n


## A soldier that just left a vehicle / parachute gets back his hit points, his weapon and his ammunition.
func restore_from_passenger(pd: Dictionary) -> void:
	var w := str(pd.get("wpn", ""))
	if w != "" and w != weapon_id:
		equip_weapon(w, false)
	var ph := float(pd.get("hp", -1.0))
	if ph > 0.0:
		hp = minf(max_hp, ph)
		ghost_hp = hp
	var pa := float(pd.get("ammo", -1.0))
	if pa >= 0.0 and ammo_max >= 0.0:
		ammo = minf(ammo_max, pa)


## The vehicle is destroyed: some riders get out wounded, the rest die with it.
func release_passengers_on_death() -> void:
	if passengers.is_empty() or battle == null:
		return
	var chance := float(def.get("survive", GameData.logi("transport", "survive_chance", 0.55)))
	if layer == "air" or flight == "heli":
		chance = float(GameData.logi("transport", "heli_survive_chance", 0.12))
	if is_fixed_wing():
		chance = 0.0                                # nobody walks away from a transport plane that falls out of the sky
	var cap := int(GameData.settings.get("unit_cap", 90))
	for p in passengers:
		var pd: Dictionary = p
		if randf() > chance or battle.unit_count(team, false) >= cap:
			continue
		var spot: Vector2 = battle.safe_landing(position + Vector2(randf_range(-24.0, 24.0), randf_range(-24.0, 24.0)))
		if spot.x < -1000.0:
			continue
		var u: Combatant = battle.spawn_entity("unit", str(pd.get("id", "rifleman")), team, spot)
		if u != null:
			u.restore_from_passenger(pd)
			u.hp = maxf(u.max_hp * 0.35, 1.0)
			u.ghost_hp = u.hp
			u.board_cd = 6.0
	passengers = []
	_pf_n = -1
	cargo_loaded = false


## Extra firepower the infantry riding inside add to the vehicle's own weapon (fire ports, hatches, door guns).
func passenger_fire() -> Dictionary:
	if passengers.size() == _pf_n and not _pf.is_empty():
		return _pf
	var dmg := 1.0
	var pierce := 0.0
	for p in passengers:
		var pd: Dictionary = p
		var wid := str(pd.get("wpn", ""))
		if wid == "":
			wid = str(GameData.get_def("unit", str(pd.get("id", ""))).get("weapon", ""))
		var port: Dictionary = GameData.weapon(wid).get("port", {})
		dmg += float(port.get("dmg", 0.0))
		pierce = maxf(pierce, float(port.get("pierce", 0.0)))
	_pf = {"dmg": minf(dmg, 1.0 + float(def.get("port_cap", 0.6))), "pierce": pierce}
	_pf_n = passengers.size()
	return _pf


# ------------------------------------------------------------------ v9: infantry weapons

func _init_weapon() -> void:
	if kind != "unit" or cls != "infantry":
		return
	var native := str(base_def.get("weapon", ""))
	if native == "" or GameData.weapon(native).is_empty():
		return
	weapon_id = native
	_build_weapon_def(native)


func weapon_data() -> Dictionary:
	return GameData.weapon(weapon_id)


func can_swap_weapon() -> bool:
	if weapon_id == "" or bool(base_def.get("weapon_lock", false)):
		return false
	return bool(GameData.weapon(weapon_id).get("swap", false))


## Gives the soldier a different weapon (resupply point kits). Damage, range, rate of fire, ammunition, targets and
## bonuses all follow the weapon; the soldier keeps his own hit points, speed and army modifiers.
func equip_weapon(wid: String, refill: bool = true) -> bool:
	if weapon_id == "" or GameData.weapon(wid).is_empty():
		return false
	weapon_id = wid
	_build_weapon_def(wid)
	if refill and ammo_max >= 0.0:
		ammo = ammo_max
	_pf_n = -1
	if overlay != null:
		overlay.queue_redraw()
	return true


func _build_weapon_def(wid: String) -> void:
	var w: Dictionary = GameData.weapon(wid)
	var native_id := str(base_def.get("weapon", wid))
	var nat: Dictionary = GameData.weapon(native_id)
	var d: Dictionary = base_def.duplicate(true)
	if wid == native_id:
		# the soldier's own numbers stand; the weapon only fills in what the data left out
		for k in ["vs", "prefer"]:
			if not d.has(k) and w.has(k):
				var v: Variant = w[k]
				d[k] = v.duplicate(true) if (v is Dictionary or v is Array) else v
		if not d.has("pierce") and float(w.get("pierce", 0.0)) > 0.0:
			d["pierce"] = float(w["pierce"])
	else:
		var rd := maxf(float(nat.get("dmg", 1.0)), 0.01)
		var rr := maxf(float(nat.get("rng", 1.0)), 0.01)
		var rc := maxf(float(nat.get("cd", 1.0)), 0.01)
		var ra := maxf(float(nat.get("ammo", 1.0)), 0.001)
		d["damage"] = float(base_def.get("damage", 10.0)) * float(w.get("dmg", 1.0)) / rd
		d["range"] = float(base_def.get("range", 100.0)) * float(w.get("rng", 1.0)) / rr
		d["cooldown"] = maxf(float(base_def.get("cooldown", 1.0)) * float(w.get("cd", 1.0)) / rc, 0.05)
		if base_def.has("ammo"):
			d["ammo"] = maxf(1.0, roundf(float(base_def["ammo"]) * float(w.get("ammo", 1.0)) / ra))
		for k2 in ["proj", "targets", "vs", "prefer", "splash", "pierce"]:
			if w.has(k2):
				var v2: Variant = w[k2]
				d[k2] = v2.duplicate(true) if (v2 is Dictionary or v2 is Array) else v2
			elif d.has(k2):
				d.erase(k2)
	if bool(w.get("suppress", false)):
		d["suppress"] = true
	elif d.has("suppress"):
		d.erase("suppress")
	def = d
	if d.has("ammo") and ammo_max >= 0.0:
		var frac := ammo_frac()
		ammo_max = float(d["ammo"])
		ammo = ammo_max * frac


func _tick_logistics(delta: float) -> void:
	if kind != "unit" or battle == null:
		return
	if board_cd > 0.0:
		board_cd -= delta
	logi_t -= delta
	if logi_t > 0.0:
		return
	var dt := 0.5
	logi_t = dt
	if parked:
		return
	if def.has("lifespan"):
		life_age += dt
		if life_age >= float(def["lifespan"]) or supply < 1.0:
			silent_remove()
			return
	var srcs: Array = battle.supply_sources(team)
	var supplied_now := false
	# 1. receive ammunition from depots and supply trucks around us
	if ammo_max >= 0.0 and layer != "air":
		for sn in srcs:
			var s := sn as Combatant
			if s == null or s == self or not s.can_supply():
				continue
			if position.distance_to(s.position) > s.supply_radius() + s.radius:
				continue
			supplied_now = true
			if ammo >= ammo_max:
				break
			var give := minf(ammo_max * s.supply_rate() * dt, ammo_max - ammo)
			if s.supply_max > 0.0:
				var cost := GameData.supply_cost(cls) * give / maxf(ammo_max, 1.0)
				if cost > s.supply:
					give *= s.supply / maxf(cost, 0.001)
					cost = s.supply
				s.supply -= cost
			ammo += give
			break
	if ammo_max >= 0.0 and layer != "air" and not supplied_now and ammo < ammo_max and battle.in_owned_sector(team, position):
		supplied_now = true
		ammo = minf(ammo_max, ammo + ammo_max * 0.025 * dt)
	# 2. trucks and helicopters refill at depots
	if supply_max > 0.0 and supply < supply_max:
		for sn in srcs:
			var d := sn as Combatant
			if d == null or d == self or not d.is_depot() or not d.can_supply():
				continue
			if position.distance_to(d.position) <= d.supply_radius() + d.radius:
				supply = minf(supply_max, supply + float(def.get("supply_rate", 40.0)) * dt)
				break
	# 3. low on ammunition: free-roaming units walk back to a supply point
	if ammo_max >= 0.0 and layer != "air" and _speed() > 0.0:
		var f := ammo_frac()
		var low := float(GameData.logi("ammo", "low_fraction", 0.25))
		if f < low and team == 0 and not low_ammo_said:
			low_ammo_said = true
			Radio.say("low_ammo", {"unit": self})
		elif f > 0.6:
			low_ammo_said = false
		if resupplying:
			supply_spot = battle.supply_spot_for(self)
			if f >= 0.85 or order != "auto" and team == 0:
				resupplying = false
		elif f < low and not supplied_now and (order == "auto" or team == 1) and not retreating and not is_logistics() and not is_transport():
			resupplying = true
			supply_spot = battle.supply_spot_for(self)
			target = null
	# 4. auto transports shuttle infantry; APCs dismount their squad when a fight starts
	if order == "auto" and kind == "unit":
		if is_transport():
			if not is_fixed_wing():
				_tick_transport(dt)
		elif not passengers.is_empty() and seats > 0 and not is_logistics():
			if target != null and is_instance_valid(target) and not target.dead:
				if position.distance_to(target.position) < _range() + 80.0:
					unload_all()


func _tick_transport(dt: float) -> void:
	var dism := float(GameData.logi("transport", "dismount_range", 330.0))
	var wait := float(GameData.logi("transport", "wait_for_load", 18.0))
	var boat := domain == "water"
	if boat:
		dism = 190.0
	match tr_state:
		"load":
			load_wait -= dt
			battle.recruit_riders(self)
			if passengers.size() >= seats or (load_wait <= 0.0 and not passengers.is_empty()):
				tr_state = "go"
			elif load_wait <= 0.0:
				load_wait = wait
		"go":
			if passengers.is_empty():
				tr_state = "return"
			else:
				var contact := false
				for n in battle.near_team(1 - team, position, 380.0):
					var c := n as Combatant
					if c != null and not c.dead and not c.is_trap():
						contact = true
						break
				if contact or position.distance_to(goal_pos) < dism:
					var landed := unload_all()
					if landed > 0 or passengers.is_empty() or not boat:
						tr_state = "return"
		"return":
			if boat:
				if position.distance_to(_transport_goal()) < 220.0:
					tr_state = "load"
					load_wait = wait
			elif position.distance_to(battle.base_pos(team)) < 460.0:
				tr_state = "load"
				load_wait = wait


func _transport_goal() -> Vector2:
	if domain == "water":
		match tr_state:
			"go":
				return battle.naval_goal(team, position, 420.0, draft)
			"return":
				var wp := Water.nearest_water(battle.base_pos(team), draft)
				return wp if wp.x > -1000.0 else position
		return position
	match tr_state:
		"go":
			return battle.objective_for(team, position, layer == "ground" and domain == "land" and str(def.get("role", "")) != "artillery")
		"return":
			return battle.base_pos(team) + Vector2(260.0 if team == 0 else -260.0, 0.0)
	return position


## Supply ships: go back to a port when empty, otherwise sail to the friendly ship that is running low, else stay with the fleet.
func _fleet_supply_goal() -> Vector2:
	var depot: Combatant = null
	var depot_d := INF
	for sn in battle.supply_sources(team):
		var d := sn as Combatant
		if d == null or d == self or not d.is_depot() or d.dead or d.layer == "air":
			continue
		var dd := position.distance_to(d.position)
		if dd < depot_d:
			depot_d = dd
			depot = d
	if supply < supply_max * 0.2 and depot != null:
		var wp0 := Water.nearest_water(depot.position, draft)
		if wp0.x > -1000.0:
			return wp0
	var needy: Combatant = null
	var nd := INF
	for n in get_tree().get_nodes_in_group("team%d" % team):
		var c := n as Combatant
		if c == null or c == self or c.dead or c.kind != "unit" or c.domain != "water" or c._speed() <= 0.0:
			continue
		if c.is_logistics() or c.is_transport():
			continue
		if c.ammo_max >= 0.0 and c.ammo_frac() < 0.6:
			var d2 := position.distance_to(c.position)
			if d2 < nd:
				nd = d2
				needy = c
	if needy != null and supply > 40.0:
		return needy.position
	if depot != null and supply < supply_max * 0.85:
		var wp1 := Water.nearest_water(depot.position, draft)
		if wp1.x > -1000.0:
			return wp1
	return position


## Supply trucks: refill at a depot when low, otherwise drive to the neediest friendly unit, else trail the army.
func _truck_goal() -> Vector2:
	var depot: Combatant = null
	var depot_d := INF
	for sn in battle.supply_sources(team):
		var d := sn as Combatant
		if d == null or d == self or not d.is_depot() or d.dead or d.layer == "air":
			continue
		var dd := position.distance_to(d.position)
		if dd < depot_d:
			depot_d = dd
			depot = d
	var low_t := float(GameData.logi("ammo", "truck_refill_below", 0.2)) * supply_max
	if supply < low_t and depot != null:
		return depot.position
	var rad := float(GameData.logi("ammo", "truck_search_radius", 1900.0))
	var needy: Combatant = null
	var nd := INF
	var front: Combatant = null
	var front_v := -INF
	var dirx := 1.0 if team == 0 else -1.0
	for n in get_tree().get_nodes_in_group("team%d" % team):
		var c := n as Combatant
		if c == null or c == self or c.dead or c.kind != "unit" or c.layer != "ground" or c.domain != "land":
			continue
		if c.is_logistics() or c.is_transport() or c._speed() <= 0.0:
			continue
		var v := c.position.x * dirx
		if v > front_v:
			front_v = v
			front = c
		if c.ammo_max >= 0.0 and c.ammo_frac() < 0.55:
			var d2 := position.distance_to(c.position)
			if d2 < nd and d2 < rad:
				nd = d2
				needy = c
	if needy != null and supply > 20.0:
		return needy.position
	if depot != null and supply < supply_max * 0.9:
		return depot.position
	if front != null:
		return front.position - Vector2(dirx * 150.0, 0.0)
	return position


# ------------------------------------------------------------------ v7: flight model

func _begin_takeoff() -> void:
	fl_mode = "takeoff"
	fl_t = float(GameData.logi("flight", "takeoff_time", 1.4))
	heading = 0.0 if team == 0 else PI
	fspeed = _speed() * 0.35
	desired_angle = heading


func _tick_parked(delta: float) -> void:
	if flight == "cargo":
		_tick_cargo_parked(delta)
		return
	rearm_left -= delta
	hp = minf(max_hp, hp + max_hp * 0.08 * delta)
	if rearm_left <= 0.0:
		parked = false
		modulate.a = 1.0
		ammo = ammo_max
		hp = max_hp
		_begin_takeoff()
		if overlay != null:
			overlay.queue_redraw()


func _park_at(p: Vector2) -> void:
	parked = true
	position = p
	target = null
	fl_mode = "rearm"
	rearm_left = float(def.get("rearm_time", GameData.logi("flight", "default_rearm_time", 10.0)))
	modulate.a = 0.0
	selected = false
	if team == 0:
		Radio.say("rearm", {"unit": self})


func _fly(delta: float, top: float) -> void:
	if parked:
		_tick_parked(delta)
		return
	var turn_r := maxf(float(def.get("turn_radius", 160.0)), 40.0)
	var cones: Dictionary = GameData.logistics.get("flight", {}).get("gun_cone_deg", {})
	var minf_ := float(GameData.logi("flight", "min_speed_factor", 0.72))
	var scouting := bool(def.get("scout", false))
	var tight := 1.0
	var aim := position + Vector2.from_angle(heading) * 400.0
	var has_target := target != null and is_instance_valid(target) and not target.dead
	# --- return to base when out of ammunition or badly hurt
	if fl_mode != "rtb" and fl_mode != "takeoff" and not scouting and flight != "drone" and ammo_max >= 0.0:
		var bingo := float(GameData.logi("flight", "bingo_hp", 0.35))
		if ammo < 1.0 or hp < max_hp * bingo:
			fl_mode = "rtb"
			fl_goal = battle.rearm_point(team, position)
			fl_t = 0.0
			target = null
			has_target = false
	match fl_mode:
		"takeoff":
			fl_t -= delta
			aim = position + Vector2.from_angle(heading) * 500.0
			if fl_t <= 0.0:
				fl_mode = "ingress"
		"rtb":
			fl_t -= delta
			if fl_t <= 0.0:
				fl_t = 1.0
				fl_goal = battle.rearm_point(team, position)
			aim = fl_goal
			if position.distance_to(fl_goal) < maxf(turn_r * 0.5, 90.0):
				_park_at(fl_goal)
				return
		"extend":
			fl_t -= delta
			aim = position + Vector2.from_angle(heading) * 600.0
			if fl_t <= 0.0:
				fl_mode = "ingress"
		"drop":
			aim = position + Vector2.from_angle(heading) * 600.0
			_tick_drop(delta)
		_:
			var ordered := order == "move" or order == "attack_move" or order == "hold"
			if flight == "orbit":
				if has_target:
					var tp := target.position
					var off := position - tp
					if off.length() > turn_r * 1.6:
						aim = tp
					else:
						aim = tp + Vector2.from_angle(off.angle() + 0.6) * turn_r
				else:
					aim = _loiter_aim(_air_goal(ordered), turn_r)
			elif flight == "cargo":
				aim = _cargo_aim(ordered, turn_r)
			elif flight == "bomber":
				aim = _air_goal(ordered)
				var tov := aim - position
				var past := absf(angle_difference(heading, tov.angle())) > deg_to_rad(100.0) and tov.length() < turn_r * 2.2
				if tov.length() < 70.0 or past:
					fl_mode = "extend"
					fl_t = turn_r * 2.4 / maxf(fspeed, 60.0)
					goal_pos = battle.pick_bombing_goal(team, position)
			elif has_target:
				var tvv := target.position + target.vel * 0.35
				aim = tvv
				var to_t := tvv - position
				var aerr := absf(angle_difference(heading, to_t.angle()))
				if flight == "drone":
					tight = 2.2 if (to_t.length() < turn_r * 1.5 and aerr > 0.8) else 1.0
				elif to_t.length() < turn_r * 1.5 and aerr > deg_to_rad(75.0):
					fl_mode = "extend"
					fl_t = turn_r * 2.3 / maxf(fspeed, 60.0)
			else:
				aim = _loiter_aim(_air_goal(ordered), turn_r)
	# --- keep inside the theatre
	var m := 140.0
	if position.x < -m or position.x > float(battle.W) + m or position.y < float(Water.Y_MIN) - m or position.y > float(Water.Y_MAX) + m:
		aim = Vector2(float(battle.W) * 0.5, Water.MID_Y)
	# --- steering with a turn-rate limit (v / R): wide turns for big aircraft, instant reversals are impossible
	var desired := (aim - position).angle()
	var diff := angle_difference(heading, desired)
	var max_turn := fspeed / turn_r * tight
	var step := clampf(diff, -max_turn * delta, max_turn * delta)
	heading = wrapf(heading + step, -PI, PI)
	bank = lerpf(bank, clampf(step / maxf(delta, 0.001) / 2.2, -1.0, 1.0), minf(1.0, delta * 5.0))
	var goal_speed := top * lerpf(1.0, minf_, clampf(absf(bank), 0.0, 1.0) * 0.6)
	if fl_mode == "takeoff":
		goal_speed = top
	fspeed = move_toward(fspeed, goal_speed, top * 0.5 * delta)
	vel = Vector2.from_angle(heading) * fspeed
	position += vel * delta
	desired_angle = heading
	# --- guns / bombs: only inside the weapon cone, so aircraft have to line up their passes
	if has_target and fl_mode != "rtb" and fl_mode != "takeoff":
		var tv := target.position - position
		var dd := tv.length() - target.radius
		var cone := deg_to_rad(float(cones.get(flight, 20.0)))
		if dd <= _range() and (cone >= TAU - 0.01 or absf(angle_difference(heading, tv.angle())) <= cone * 0.5):
			_try_fire()


## Cargo plane: straight run-in over the drop zone (re-attempted from a long final if it overshoots), then the stick is released.
func _cargo_aim(ordered: bool, turn_r: float) -> Vector2:
	var crate_min := float(GameData.logi("airdrop", "crate_min", 150.0))
	if passengers.is_empty() and supply < crate_min:
		fl_mode = "rtb"
		fl_goal = battle.rearm_point(team, position)
		fl_t = 0.0
		drop_active = false
		order = "auto"
		return fl_goal
	if not drop_active:
		drop_zone = order_pos if ordered else battle.airdrop_zone(team, position)
		drop_active = true
	var to := drop_zone - position
	if to.length() < 90.0:
		_begin_drop()
		return position + Vector2.from_angle(heading) * 600.0
	var past := absf(angle_difference(heading, to.angle())) > deg_to_rad(100.0) and to.length() < turn_r * 2.2
	if past:
		fl_mode = "extend"
		fl_t = turn_r * 2.4 / maxf(fspeed, 60.0)
	return drop_zone


func _begin_drop() -> void:
	fl_mode = "drop"
	drop_t = 0.0
	drop_left = passengers.size()
	drop_crate_due = supply >= float(GameData.logi("airdrop", "crate_min", 150.0))
	if team == 0:
		Radio.say("airdrop_go", {"unit": self})


func _tick_drop(delta: float) -> void:
	drop_t -= delta
	if drop_crate_due:
		drop_crate_due = false
		var amt := minf(supply, float(GameData.logi("airdrop", "crate_supply", 250.0)))
		supply -= amt
		battle.launch_airdrop(self, "crate", {"supply": amt}, position)
	if drop_t > 0.0:
		return
	if not passengers.is_empty() and drop_left > 0:
		var pd: Dictionary = passengers.pop_front()
		drop_left -= 1
		drop_t = float(GameData.logi("airdrop", "stick_gap", 0.2))
		_pf_n = -1
		battle.launch_airdrop(self, "para", pd, position)
		if overlay != null:
			overlay.queue_redraw()
		return
	drop_active = false
	cargo_loaded = not passengers.is_empty()
	order = "auto"
	fl_mode = "rtb"
	fl_goal = battle.rearm_point(team, position)
	fl_t = 0.0


## Parked cargo planes restock crates and wait for infantry to climb aboard before the next sortie.
func _tick_cargo_parked(delta: float) -> void:
	rearm_left -= delta
	hp = minf(max_hp, hp + max_hp * 0.08 * delta)
	supply = minf(supply_max, supply + float(def.get("supply_rate", 40.0)) * delta)
	load_wait -= delta
	if load_wait <= 0.0:
		load_wait = 1.0
		battle.recruit_riders(self)
	if rearm_left > 0.0:
		return
	var has_load := not passengers.is_empty() or supply >= float(GameData.logi("airdrop", "crate_min", 150.0))
	var filled := passengers.size() >= int(ceil(float(seats) * 0.5))
	if has_load and (filled or rearm_left <= -20.0):
		parked = false
		modulate.a = 1.0
		hp = max_hp
		drop_active = false
		_begin_takeoff()
		if overlay != null:
			overlay.queue_redraw()


func _air_goal(ordered: bool) -> Vector2:
	if ordered:
		return order_pos
	return goal_pos


## Holding pattern: fly a circle around the point instead of hovering on it.
func _loiter_aim(p: Vector2, turn_r: float) -> Vector2:
	var off := position - p
	if off.length() > turn_r * 1.5:
		return p
	return p + Vector2.from_angle(off.angle() + 0.7) * turn_r


# ------------------------------------------------------------------- damage

## `pierce` is subtracted from armor for this hit (armor-piercing weapons).
func take_damage(amount: float, source_team: int, pierce: float = 0.0) -> void:
	if dead:
		return
	if mark_t > 0.0:
		amount *= 1.25
	if aps_t <= 0.0 and kind == "unit" and pierce >= 8.0 and amount <= 220.0 and abilities.has("aps"):
		aps_t = 12.0                            # hard-kill: the incoming missile / rocket is shot down
		flash = 0.6
		if battle != null:
			battle.spawn_explosion(position + Vector2.from_angle(desired_angle) * (radius + 12.0), 22.0, false, 0.35)
			if team == 0 and battle.hud != null:
				battle.hud.toast("%s: active protection intercepted a missile" % str(def.get("name", id)))
		return
	var eff_armor := maxf(armor + ((4.0 if abilities.has("hull_down") else 3.0) if dug_in else 0.0) - pierce, 0.0)
	var dmg := maxf(amount * 0.2, amount - eff_armor)
	if dug_in:
		dmg *= 0.8
	if source_team >= 0 and source_team != team and battle != null:
		battle.note_damage(source_team, minf(dmg, maxf(hp, 0.0)))
	hp -= dmg
	ghost_wait = 0.4
	flash = 1.0
	if team == 0 and hp > 0.0 and battle != null:
		battle.note_hit(self)
	if hp <= 0.0:
		die(source_team)


func die(source_team: int) -> void:
	if dead:
		return
	dead = true
	release_passengers_on_death()
	battle.on_combatant_died(self, source_team)
	queue_free()


# ------------------------------------------------------------------- saving

func to_dict() -> Dictionary:
	return {"t": kind, "id": id, "team": team, "x": position.x, "y": position.y,
		"hp": hp, "cd": cooldown_t, "rot": desired_angle, "sdir": strafe_dir, "lane": lane_y, "st": spawn_t,
		"ord": order, "ox": order_pos.x, "oy": order_pos.y,
		"face": facing, "cl": cargo_loaded, "pb": prep_bought, "exp": explored,
		"am": ammo, "sup": supply, "ps": passengers, "hd": heading, "fm": fl_mode, "pk": parked, "rl": rearm_left, "tr": tr_state, "wp": weapon_id}


func from_dict(d: Dictionary) -> void:
	hp = float(d.get("hp", hp))
	cooldown_t = float(d.get("cd", 0.0))
	desired_angle = float(d.get("rot", desired_angle))
	hull = desired_angle
	strafe_dir = float(d.get("sdir", 1.0))
	lane_y = float(d.get("lane", position.y))
	spawn_t = float(d.get("st", spawn_t))
	if d.has("ord"):
		order = str(d.get("ord", order))
		order_pos = Vector2(float(d.get("ox", 0.0)), float(d.get("oy", 0.0)))
	facing = float(d.get("face", facing))
	cargo_loaded = bool(d.get("cl", false))
	if d.has("ps"):
		var psv: Variant = d["ps"]
		if typeof(psv) == TYPE_ARRAY:
			passengers = psv
	cargo_loaded = not passengers.is_empty()
	var wsaved := str(d.get("wp", ""))
	if wsaved != "" and weapon_id != "" and wsaved != weapon_id:
		equip_weapon(wsaved, false)
	if d.has("am"):
		ammo = float(d["am"])
	supply = float(d.get("sup", supply))
	ghost_hp = hp
	heading = float(d.get("hd", desired_angle))
	tr_state = str(d.get("tr", "load"))
	if is_fixed_wing():
		fspeed = _speed()
		fl_mode = str(d.get("fm", "ingress"))
		if fl_mode == "takeoff":
			fl_mode = "ingress"
		parked = bool(d.get("pk", false))
		rearm_left = float(d.get("rl", 0.0))
		if parked:
			modulate.a = 0.0
	prep_bought = bool(d.get("pb", false))
	explored = bool(d.get("exp", false))
	if sprite != null:
		sprite.rotation = desired_angle if rotates else facing


# ------------------------------------------------------------------- drawing

func _draw() -> void:
	var tcol := SpriteLib.team_color(team)
	if is_trap():
		if team == 0:
			var cfg: Dictionary = def.get("trap", {})
			var tr := float(cfg.get("slow", {}).get("radius", cfg.get("radius", 20.0)))
			draw_arc(Vector2.ZERO, tr, 0.0, TAU, 24, Color(tcol, 0.35), 1.0)
		return
	if parked:
		return
	if domain == "water" or domain == "sub":
		_draw_wake()
	if selected:
		var sr := radius + 6.0
		MilTheme.draw_brackets(self, Rect2(Vector2(-sr, -sr), Vector2(sr, sr) * 2.0), MilTheme.GOOD, 6.0, 1.6)
		if order == "move" or order == "attack_move":
			var col := MilTheme.GOOD if order == "move" else MilTheme.WARN
			draw_dashed_line(Vector2.ZERO, order_pos - position, Color(col, 0.45), 1.2, 6.0)
		elif order == "hold":
			draw_arc(Vector2.ZERO, radius + 10.0, -PI * 0.2, PI * 0.2, 6, Color(MilTheme.WARN, 0.8), 2.0)
	if dug_in:
		draw_arc(Vector2.ZERO, radius + 8.0, PI * 0.15, PI * 0.85, 8, Color(MilTheme.AMBER, 0.7), 2.0)
		draw_arc(Vector2.ZERO, radius + 8.0, PI * 1.15, PI * 1.85, 8, Color(MilTheme.AMBER, 0.7), 2.0)
	if sieged:
		MilTheme.draw_brackets(self, Rect2(Vector2(-radius, -radius), Vector2(radius, radius) * 2.0), Color(MilTheme.AMBER, 0.6), 5.0, 1.4)
	if mark_t > 0.0:
		draw_arc(Vector2.ZERO, radius + 5.0, 0.0, TAU, 20, Color(MilTheme.BAD, 0.85), 1.5)
		draw_line(Vector2(-radius - 9.0, 0), Vector2(-radius - 2.0, 0), Color(MilTheme.BAD, 0.9), 1.5)
		draw_line(Vector2(radius + 9.0, 0), Vector2(radius + 2.0, 0), Color(MilTheme.BAD, 0.9), 1.5)
	if layer == "air":
		var py := -(radius + 4.0)
		draw_colored_polygon(PackedVector2Array([Vector2(0, py), Vector2(-4, py - 7), Vector2(4, py - 7)]), Color(tcol, 0.95))
	elif domain != "water" and domain != "sub":
		# four tactical corner ticks instead of a full circle
		var r := radius + 3.0
		for k in 4:
			var ang := float(k) * PI * 0.5 + PI * 0.25
			draw_arc(Vector2.ZERO, r, ang - 0.30, ang + 0.30, 6, Color(tcol, 0.85), 2.0)


## UI scale for bars and labels: they grow when the camera is zoomed out so they stay readable.
func _ui_scale() -> float:
	if battle == null or battle.cam == null:
		return 1.0
	return clampf(0.85 / maxf(battle.cam.zoom.x, 0.2), 1.0, 2.6)


static func hp_color(frac: float) -> Color:
	var green := Color(0.46, 0.86, 0.36)
	var amber := Color(0.98, 0.78, 0.22)
	var red := Color(0.94, 0.27, 0.21)
	if frac > 0.5:
		return amber.lerp(green, clampf((frac - 0.5) * 2.0, 0.0, 1.0))
	return red.lerp(amber, clampf(frac * 2.0, 0.0, 1.0))


## Health bar, ammunition / supply, passenger pips, weapon tag and status text. Drawn by the Overlay child
## (z_index 100) so nothing is ever hidden by other sprites. The bar is smooth (no segments), with a pale trail
## where damage was just taken and the army's flag beside it.
func draw_overlay(ci: CanvasItem) -> void:
	var tcol := SpriteLib.team_color(team)
	var us := _ui_scale()
	var mono := MilTheme.font_mono()
	var font := MilTheme.font_bold()
	var bar_on := (hp < max_hp - 0.5 and not is_trap()) or kind == "base" or selected
	var w := maxf(radius * 2.0, 30.0) * us
	var h := 5.0 * us
	var bx := -w * 0.5
	var by := -(radius + 12.0 * us)
	var row_y := by + h + 3.0 * us           # y of the next free row under the bar
	if bar_on:
		var frac := clampf(hp / maxf(max_hp, 1.0), 0.0, 1.0)
		var plate := Rect2(bx - 1.5, by - 1.5, w + 3.0, h + 3.0)
		ci.draw_rect(plate, Color(0.02, 0.025, 0.03, 0.86))
		ci.draw_rect(Rect2(bx, by, w, h), Color(0.14, 0.15, 0.15, 0.95))
		var gf := clampf(ghost_hp / maxf(max_hp, 1.0), 0.0, 1.0)
		if gf > frac + 0.002:
			ci.draw_rect(Rect2(bx + w * frac, by, w * (gf - frac), h), Color(1.0, 0.95, 0.85, 0.62))
		var col := hp_color(frac)
		ci.draw_rect(Rect2(bx, by, w * frac, h), col)
		ci.draw_rect(Rect2(bx, by, w * frac, maxf(1.0, h * 0.28)), Color(1, 1, 1, 0.24))
		ci.draw_rect(plate, Color(0.95, 0.22, 0.2, 0.95) if frac < 0.25 else Color(tcol, 0.55), false, 1.0)
		if kind == "unit" and not is_trap():
			Flags.draw(ci, Rect2(bx - 15.0 * us, by - 1.5 * us, 12.0 * us, 8.0 * us), Flags.faction_of(team), team)
		else:
			ci.draw_rect(Rect2(bx - 5.0 * us, by - 1.5, 3.0 * us, h + 3.0), tcol)
		if selected or kind == "base":
			var htxt := "%d / %d" % [int(ceilf(hp)), int(max_hp)] if kind == "base" else "%d" % int(ceilf(hp))
			var hp_pos := Vector2(bx, row_y + 7.0 * us)
			ci.draw_string_outline(mono, hp_pos, htxt, HORIZONTAL_ALIGNMENT_RIGHT, w, int(9.0 * us), 3, Color(0, 0, 0, 0.9))
			ci.draw_string(mono, hp_pos, htxt, HORIZONTAL_ALIGNMENT_RIGHT, w, int(9.0 * us), Color(0.92, 0.95, 0.92))
			row_y += 10.0 * us
	if parked:
		return
	if not bar_on and kind == "unit" and cls != "infantry" and not is_trap():
		Flags.draw(ci, Rect2(-6.0 * us, by - 1.5 * us, 12.0 * us, 8.0 * us), Flags.faction_of(team), team)
	if kind == "unit":
		var low_ammo := ammo_max >= 0.0 and ammo_frac() < 0.25 and team == 0
		if selected or low_ammo:
			if ammo_max >= 0.0:
				var af := ammo_frac()
				ci.draw_rect(Rect2(bx, row_y, w, 3.0 * us), Color(0, 0, 0, 0.72))
				ci.draw_rect(Rect2(bx, row_y, w * af, 3.0 * us), Color(0.97, 0.78, 0.26) if af > 0.25 else Color(0.95, 0.3, 0.2))
				row_y += 4.5 * us
			if supply_max > 0.0:
				ci.draw_rect(Rect2(bx, row_y, w, 3.0 * us), Color(0, 0, 0, 0.72))
				ci.draw_rect(Rect2(bx, row_y, w * clampf(supply / supply_max, 0.0, 1.0), 3.0 * us), Color(0.42, 0.76, 0.97))
				row_y += 4.5 * us
		if seats > 0 and (selected or not passengers.is_empty()):
			if seats <= 16:
				var ps := 4.0 * us
				var tot := float(seats) * (ps + 1.5 * us) - 1.5 * us
				var px := -tot * 0.5
				for i in seats:
					var filled: bool = i < passengers.size()
					ci.draw_rect(Rect2(px + float(i) * (ps + 1.5 * us), row_y, ps, ps), Color(0.98, 0.72, 0.2) if filled else Color(1, 1, 1, 0.16))
				row_y += ps + 2.5 * us
			else:
				var stxt := "%d/%d" % [passengers.size(), seats]
				var sp := Vector2(-30.0 * us, row_y + 8.0 * us)
				ci.draw_string_outline(mono, sp, stxt, HORIZONTAL_ALIGNMENT_CENTER, 60.0 * us, int(9.0 * us), 3, Color(0, 0, 0, 0.9))
				ci.draw_string(mono, sp, stxt, HORIZONTAL_ALIGNMENT_CENTER, 60.0 * us, int(9.0 * us), Color(0.98, 0.78, 0.3))
				row_y += 10.0 * us
		if selected and weapon_id != "":
			var wn := str(GameData.weapon(weapon_id).get("short", weapon_id)).to_upper()
			var wp2 := Vector2(-40.0 * us, row_y + 7.0 * us)
			ci.draw_string_outline(mono, wp2, wn, HORIZONTAL_ALIGNMENT_CENTER, 80.0 * us, int(8.0 * us), 3, Color(0, 0, 0, 0.9))
			ci.draw_string(mono, wp2, wn, HORIZONTAL_ALIGNMENT_CENTER, 80.0 * us, int(8.0 * us), MilTheme.AMBER)
	# status text stacks upward from just above the bar
	var status: Array = []
	if resupplying:
		status.append(["RESUPPLYING", Color(0.97, 0.78, 0.26)])
	if retreating:
		status.append(["FALLING BACK", MilTheme.WARN])
	if scoot_t > 0.0:
		status.append(["RELOCATING", MilTheme.AMBER])
	if selected and abilities.has("aps") and aps_t > 0.0:
		status.append(["APS RECHARGING %ds" % int(ceilf(aps_t)), MilTheme.DIM])
	if not online():
		status.append(["NO POWER", MilTheme.WARN])
	if flight == "cargo" and fl_mode == "drop":
		status.append(["DROPPING", MilTheme.AMBER])
	var sy := by - 6.0 * us
	for st in status:
		var sw := 110.0 * us
		var stxt2: String = str(st[0])
		var scol: Color = st[1]
		ci.draw_string_outline(font, Vector2(-sw * 0.5, sy), stxt2, HORIZONTAL_ALIGNMENT_CENTER, sw, int(10.0 * us), 4, Color(0, 0, 0, 0.9))
		ci.draw_string(font, Vector2(-sw * 0.5, sy), stxt2, HORIZONTAL_ALIGNMENT_CENTER, sw, int(10.0 * us), scol)
		sy -= 12.0 * us
	if kind == "national" or kind == "base":
		var lw := maxf(radius * 2.0 + 70.0, 110.0)
		var lp := Vector2(-lw * 0.5, radius + 17.0)
		var nm := str(def.get("name", id)).to_upper()
		ci.draw_string_outline(font, lp, nm, HORIZONTAL_ALIGNMENT_CENTER, lw, 12, 5, Color(0, 0, 0, 0.9))
		ci.draw_string(font, lp, nm, HORIZONTAL_ALIGNMENT_CENTER, lw, 12, tcol.lightened(0.5))


## V-shaped wake behind a moving ship (fainter for submarines).
func _draw_wake() -> void:
	if vel.length_squared() < 4.0:
		return
	var a := sprite.rotation if sprite != null else desired_angle
	var fwd := Vector2.from_angle(a)
	var side := fwd.orthogonal()
	var half := float(def.get("size", 60)) * GameData.sprite_scale() * 0.5
	var stern := -fwd * half * 0.85
	var spread := float(def.get("size", 60)) * GameData.sprite_scale() * 0.2
	var al := 0.18 if domain == "sub" else 0.4
	draw_line(stern, stern - fwd * half * 0.9 + side * spread, Color(1, 1, 1, al), 2.0)
	draw_line(stern, stern - fwd * half * 0.9 - side * spread, Color(1, 1, 1, al), 2.0)
	draw_line(stern - fwd * half * 0.15, stern - fwd * half * 0.7, Color(1, 1, 1, al * 0.8), 3.0)


## Holds the health bar and labels so they always draw above every sprite and effect.
class Overlay extends Node2D:
	var owner_c = null

	func _init() -> void:
		z_as_relative = false
		z_index = 100

	func _draw() -> void:
		if owner_c != null and is_instance_valid(owner_c):
			owner_c.draw_overlay(self)


## The national flag flying over a capital.
class FlagPole extends Node2D:
	var owner_c = null
	var _t := 0.0

	func _init() -> void:
		z_as_relative = false
		z_index = 60

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		if owner_c == null or not is_instance_valid(owner_c):
			return
		var tm: int = owner_c.team
		Flags.draw_waving(self, Rect2(Vector2.ZERO, Vector2(46.0, 28.0)), Flags.faction_of(tm), _t + float(tm) * 1.7, tm)
