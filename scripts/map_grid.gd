class_name MapGrid
extends RefCounted
## The battlefield as a grid of TILES (one tile = 16 x 16 px, 400 x 133 tiles).
##
## Every system reads the same grid, so what you SEE is what units collide with:
##   * the terrain art (trees are drawn on forest tiles, the water shader on water tiles, ...)
##   * movement and pathfinding (water.gd, combatant.gd)
##   * the minimap and the in-game map editor (map_editor.gd)
##
## Two layers:
##   terrain  grass . | dirt , | forest T | rocks ^ | shallows ~ | river = | deep water #
##   overlay  nothing . | road r | bridge b          (a bridge sits ON a water tile)
##
## A map file (data/maps/<id>.json) may contain  "grid": {"terrain": [133 strings of 400 chars], "overlay": [...]}.
## Maps without a grid keep their old procedural layout (rivers / roads / bridges from the json); the grid is then
## derived from it, forests are added, and the editor can save the result as a real tile map.

const COLS := 400
const ROWS := 133
const CELL := 16
const Y_MIN := -560

const GRASS := 0
const DIRT := 1
const FOREST := 2
const ROCK := 3
const SHALLOW := 4
const RIVER := 5
const DEEP := 6

const O_NONE := 0
const O_ROAD := 1
const O_BRIDGE := 2

const T_CHARS := ".,T^~=#"
const O_CHARS := ".rb"
const T_NAMES := ["Grass", "Dirt", "Forest", "Rocks", "Shallows (ford)", "River", "Deep water"]
const T_COLORS := [
	Color(0.20, 0.30, 0.12), Color(0.43, 0.34, 0.20), Color(0.05, 0.20, 0.07), Color(0.45, 0.45, 0.42),
	Color(0.26, 0.52, 0.54), Color(0.14, 0.35, 0.57), Color(0.04, 0.13, 0.31),
]
const SDF_MAX := 8.0

## Editor tools: 0-6 = terrain codes, 7 = road (becomes a bridge over water), 8 = erase road / bridge.
const TOOL_ROAD := 7
const TOOL_ERASE := 8

static var base := PackedByteArray()      # terrain code per tile
static var over := PackedByteArray()      # overlay code per tile
static var solid := PackedByteArray()     # 1 = trees / rocks (static scenery)
static var bld := PackedByteArray()       # buildings standing on the tile (count)
static var vsolid := PackedByteArray()    # vehicles never enter: solid or building, grown by one tile
static var isolid := PackedByteArray()    # soldiers cannot enter (rocks)
static var custom := false                # the map came with a tile grid
static var rev := 0                       # bumps whenever the grid changes
static var infantry_forest := 0.55


# ------------------------------------------------------------------ setup

## Call after Water.configure() and RoadNet.configure().
static func configure(m: Dictionary) -> void:
	var n := COLS * ROWS
	base = PackedByteArray()
	over = PackedByteArray()
	solid = PackedByteArray()
	bld = PackedByteArray()
	vsolid = PackedByteArray()
	isolid = PackedByteArray()
	base.resize(n)
	over.resize(n)
	solid.resize(n)
	bld.resize(n)
	vsolid.resize(n)
	isolid.resize(n)
	custom = false
	infantry_forest = float(GameData.logi("tiles", "forest_infantry_speed", 0.55))
	var g: Variant = m.get("grid", null)
	if typeof(g) == TYPE_DICTIONARY and _parse(g as Dictionary):
		custom = true
		_push_to_world()
	else:
		_pull_from_world()
	rebuild()


static func _parse(g: Dictionary) -> bool:
	var tr: Variant = g.get("terrain", null)
	if typeof(tr) != TYPE_ARRAY:
		return false
	var rows: Array = tr
	if rows.is_empty():
		return false
	var ov: Array = []
	var ov_raw: Variant = g.get("overlay", null)
	if typeof(ov_raw) == TYPE_ARRAY:
		ov = ov_raw
	for y in mini(ROWS, rows.size()):
		var s := str(rows[y])
		for x in mini(COLS, s.length()):
			var t := T_CHARS.find(s.substr(x, 1))
			base[y * COLS + x] = t if t >= 0 else GRASS
	for y in mini(ROWS, ov.size()):
		var s2 := str(ov[y])
		for x in mini(COLS, s2.length()):
			var o := O_CHARS.find(s2.substr(x, 1))
			over[y * COLS + x] = o if o >= 0 else O_NONE
	_sanitize()
	return true


## A bridge needs water under it; roads cannot lie on rocks / trees / water.
static func _sanitize() -> void:
	for i in COLS * ROWS:
		var t := int(base[i])
		var o := int(over[i])
		if o == O_BRIDGE and t < SHALLOW:
			over[i] = O_ROAD
		elif o == O_ROAD and t >= SHALLOW:
			over[i] = O_BRIDGE
		if int(over[i]) != O_NONE and (t == FOREST or t == ROCK):
			base[i] = GRASS


## Grid -> the systems that were written before the grid existed (water kinds, bridges, road cells).
static func _push_to_world() -> void:
	var n := COLS * ROWS
	var k := PackedByteArray()
	var b := PackedByteArray()
	var r := PackedByteArray()
	k.resize(n)
	b.resize(n)
	r.resize(n)
	for i in n:
		var t := int(base[i])
		k[i] = t - 3 if t >= SHALLOW else 0
		b[i] = 1 if int(over[i]) == O_BRIDGE else 0
		r[i] = 1 if int(over[i]) != O_NONE else 0
	Water.apply_layers(k, b, _bridge_rects())
	RoadNet.apply_cells(r)


## Old procedural maps: read the grid back from the water / road systems.
static func _pull_from_world() -> void:
	Water.ensure_built()
	var n := COLS * ROWS
	var rg: PackedByteArray = RoadNet.grid
	for i in n:
		var k := int(Water.kinds[i])
		base[i] = 0 if k == 0 else k + 3
		if int(Water.bridge_cells[i]) == 1:
			over[i] = O_BRIDGE
		elif rg.size() == n and int(rg[i]) == 1 and k == 0:
			over[i] = O_ROAD


@warning_ignore("integer_division")
static func _bridge_rects() -> Array:
	var n := COLS * ROWS
	var seen := PackedByteArray()
	seen.resize(n)
	var out: Array = []
	for i in n:
		if int(over[i]) != O_BRIDGE or int(seen[i]) == 1:
			continue
		var stack: Array = [i]
		seen[i] = 1
		var x0 := COLS
		var x1 := -1
		var y0 := ROWS
		var y1 := -1
		while not stack.is_empty():
			var c: int = stack.pop_back()
			var cx := c % COLS
			var cy := c / COLS
			x0 = mini(x0, cx)
			x1 = maxi(x1, cx)
			y0 = mini(y0, cy)
			y1 = maxi(y1, cy)
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nx: int = cx + d.x
				var ny: int = cy + d.y
				if nx < 0 or ny < 0 or nx >= COLS or ny >= ROWS:
					continue
				var j := ny * COLS + nx
				if int(over[j]) == O_BRIDGE and int(seen[j]) == 0:
					seen[j] = 1
					stack.append(j)
		out.append(Rect2(float(x0 * CELL), float(Y_MIN + y0 * CELL), float((x1 - x0 + 1) * CELL), float((y1 - y0 + 1) * CELL)))
	return out


## Recomputes the collision layers from the terrain (call after the grid changed).
static func rebuild() -> void:
	var n := COLS * ROWS
	solid.fill(0)
	isolid.fill(0)
	for i in n:
		var t := int(base[i])
		if t == FOREST or t == ROCK:
			if int(over[i]) == O_NONE:
				solid[i] = 1
		if t == ROCK or (t == FOREST and infantry_forest <= 0.0):
			isolid[i] = 1
	vsolid.fill(0)
	for cy in ROWS:
		for cx in COLS:
			var i2 := cy * COLS + cx
			if int(solid[i2]) != 0 or int(bld[i2]) != 0:
				_grow(cx, cy)
	rev += 1


static func _grow(cx: int, cy: int) -> void:
	for dy in range(-1, 2):
		var yy := cy + dy
		if yy < 0 or yy >= ROWS:
			continue
		for dx in range(-1, 2):
			var xx := cx + dx
			if xx < 0 or xx >= COLS:
				continue
			vsolid[yy * COLS + xx] = 1


## Editor / game: grid changed -> collision, water kinds, bridges and road cells follow.
static func commit() -> void:
	_sanitize()
	rebuild()
	_push_to_world()


# ------------------------------------------------------------------ queries

static func cell_of(p: Vector2) -> Vector2i:
	return Vector2i(clampi(int(floorf(p.x / float(CELL))), 0, COLS - 1),
		clampi(int(floorf((p.y - float(Y_MIN)) / float(CELL))), 0, ROWS - 1))


static func center_of(c: Vector2i) -> Vector2:
	return Vector2((float(c.x) + 0.5) * float(CELL), float(Y_MIN) + (float(c.y) + 0.5) * float(CELL))


static func terrain_at(p: Vector2) -> int:
	if base.size() == 0:
		return GRASS
	var c := cell_of(p)
	return int(base[c.y * COLS + c.x])


static func overlay_at(p: Vector2) -> int:
	if over.size() == 0:
		return O_NONE
	var c := cell_of(p)
	return int(over[c.y * COLS + c.x])


static func _solid_xy(x: float, y: float) -> int:
	var cx := int(floorf(x / float(CELL)))
	var cy := int(floorf((y - float(Y_MIN)) / float(CELL)))
	if cx < 0 or cy < 0 or cx >= COLS or cy >= ROWS:
		return 0
	return int(solid[cy * COLS + cx])


## Can a unit of this kind stand here? Vehicles are blocked by trees and rocks (their body is probed, not just the
## centre point), soldiers only by rocks (they can walk between the trees, slowly). Buildings are handled by the
## traffic code in combatant.gd and by path planning.
static func walk_ok(p: Vector2, infantry: bool, r: float) -> bool:
	if solid.size() == 0:
		return true
	if infantry:
		var c := cell_of(p)
		return int(isolid[c.y * COLS + c.x]) == 0
	if _solid_xy(p.x, p.y) != 0:
		return false
	var pr := minf(r * 0.55, 13.0)
	if pr < 4.0:
		return true
	return _solid_xy(p.x + pr, p.y) == 0 and _solid_xy(p.x - pr, p.y) == 0 \
		and _solid_xy(p.x, p.y + pr) == 0 and _solid_xy(p.x, p.y - pr) == 0


## Soldiers slow down in forests.
static func foot_mult(p: Vector2) -> float:
	if base.size() == 0:
		return 1.0
	var c := cell_of(p)
	if int(base[c.y * COLS + c.x]) == FOREST and int(over[c.y * COLS + c.x]) == O_NONE:
		return infantry_forest
	return 1.0


static func veh_blocked(i: int) -> bool:
	return vsolid.size() > i and int(vsolid[i]) != 0


static func foot_blocked(i: int) -> bool:
	return isolid.size() > i and int(isolid[i]) != 0


## Path planner test (water.gd): is this point open for the path level? 4 / 6 = vehicles, 5 = soldiers.
static func open_at(p: Vector2, level: int) -> bool:
	if vsolid.size() == 0:
		return true
	var c := cell_of(p)
	var i := c.y * COLS + c.x
	if level == 5:
		return int(isolid[i]) == 0
	return int(vsolid[i]) == 0


# ------------------------------------------------------------------ buildings

## Buildings are obstacles for vehicle path planning. Called when a structure appears (add) or disappears.
static func block_circle(p: Vector2, r: float, add: bool) -> void:
	if bld.size() == 0:
		return
	var cx0 := maxi(0, int(floorf((p.x - r) / float(CELL))))
	var cx1 := mini(COLS - 1, int(floorf((p.x + r) / float(CELL))))
	var cy0 := maxi(0, int(floorf((p.y - r - float(Y_MIN)) / float(CELL))))
	var cy1 := mini(ROWS - 1, int(floorf((p.y + r - float(Y_MIN)) / float(CELL))))
	for cy in range(cy0, cy1 + 1):
		for cx in range(cx0, cx1 + 1):
			if center_of(Vector2i(cx, cy)).distance_to(p) > r + 4.0:
				continue
			var i := cy * COLS + cx
			var v := int(bld[i]) + (1 if add else -1)
			bld[i] = clampi(v, 0, 250)
	for cy in range(maxi(0, cy0 - 1), mini(ROWS - 1, cy1 + 1) + 1):
		for cx in range(maxi(0, cx0 - 1), mini(COLS - 1, cx1 + 1) + 1):
			var hit := 0
			for dy in range(-1, 2):
				var yy := cy + dy
				if yy < 0 or yy >= ROWS:
					continue
				for dx in range(-1, 2):
					var xx := cx + dx
					if xx < 0 or xx >= COLS:
						continue
					var j := yy * COLS + xx
					if int(solid[j]) != 0 or int(bld[j]) != 0:
						hit = 1
			vsolid[cy * COLS + cx] = hit
	Water.refresh_cells(cx0 - 2, cy0 - 2, cx1 + 2, cy1 + 2)


# ------------------------------------------------------------------ procedural forests (maps without a grid)

## Marks the cells under a tree as forest (only on plain ground).
static func stamp_tree(pos: Vector2, r: float) -> void:
	var rr := r * 0.85
	var cx0 := maxi(0, int(floorf((pos.x - rr) / float(CELL))))
	var cx1 := mini(COLS - 1, int(floorf((pos.x + rr) / float(CELL))))
	var cy0 := maxi(0, int(floorf((pos.y - rr - float(Y_MIN)) / float(CELL))))
	var cy1 := mini(ROWS - 1, int(floorf((pos.y + rr - float(Y_MIN)) / float(CELL))))
	for cy in range(cy0, cy1 + 1):
		for cx in range(cx0, cx1 + 1):
			if center_of(Vector2i(cx, cy)).distance_to(pos) > rr:
				continue
			var i := cy * COLS + cx
			var t := int(base[i])
			if (t == GRASS or t == DIRT) and int(over[i]) == O_NONE:
				base[i] = FOREST


# ------------------------------------------------------------------ editing

## Paints one tile. tool_id: 0-6 terrain, 7 road (a bridge when the tile is water), 8 erase road / bridge.
static func paint(cx: int, cy: int, tool_id: int) -> void:
	if cx < 0 or cy < 0 or cx >= COLS or cy >= ROWS:
		return
	var i := cy * COLS + cx
	if tool_id <= DEEP:
		base[i] = tool_id
		var o := int(over[i])
		if tool_id >= SHALLOW:
			if o == O_ROAD:
				over[i] = O_BRIDGE        # a road crossing new water becomes a bridge
		else:
			if o == O_BRIDGE:
				over[i] = O_ROAD
			if tool_id == FOREST or tool_id == ROCK:
				over[i] = O_NONE
	elif tool_id == TOOL_ROAD:
		if int(base[i]) >= SHALLOW:
			over[i] = O_BRIDGE
		else:
			over[i] = O_ROAD
			if int(base[i]) == FOREST or int(base[i]) == ROCK:
				base[i] = GRASS
	else:
		over[i] = O_NONE


static func set_cell(i: int, b: int, o: int) -> void:
	base[i] = b
	over[i] = o


## Colours used by PNG export / import: [colour, terrain code (-1 = keep), overlay code].
static func palette_entries() -> Array:
	var out: Array = []
	for t in 7:
		out.append([T_COLORS[t], t, O_NONE])
	out.append([Color(0.58, 0.52, 0.40), -1, O_ROAD])
	out.append([Color(0.62, 0.42, 0.20), -1, O_BRIDGE])
	return out


## What an editor pixel shows for a tile.
static func tile_color(i: int) -> Color:
	var c: Color = T_COLORS[int(base[i])]
	var o := int(over[i])
	if o == O_ROAD:
		return Color(0.58, 0.52, 0.40)
	if o == O_BRIDGE:
		return Color(0.62, 0.42, 0.20)
	return c


static func to_dict() -> Dictionary:
	var trows: Array = []
	var orows: Array = []
	for cy in ROWS:
		var tb := PackedByteArray()
		var ob := PackedByteArray()
		tb.resize(COLS)
		ob.resize(COLS)
		for cx in COLS:
			var i := cy * COLS + cx
			tb[cx] = T_CHARS.unicode_at(int(base[i]))
			ob[cx] = O_CHARS.unicode_at(int(over[i]))
		trows.append(tb.get_string_from_ascii())
		orows.append(ob.get_string_from_ascii())
	return {"cols": COLS, "rows": ROWS, "cell": CELL, "y_min": Y_MIN, "terrain": trows, "overlay": orows}


# ------------------------------------------------------------------ water image (for the water shader)

## Distance (in tiles, centre to centre) from every tile to the nearest tile with mask == 1.
static func _dist(mask: PackedByteArray) -> PackedFloat32Array:
	var n := COLS * ROWS
	var d := PackedFloat32Array()
	d.resize(n)
	for i in n:
		d[i] = 0.0 if int(mask[i]) == 1 else 9999.0
	for cy in ROWS:
		for cx in COLS:
			var i := cy * COLS + cx
			var v := d[i]
			if cx > 0:
				v = minf(v, d[i - 1] + 1.0)
			if cy > 0:
				v = minf(v, d[i - COLS] + 1.0)
				if cx > 0:
					v = minf(v, d[i - COLS - 1] + 1.4142)
				if cx < COLS - 1:
					v = minf(v, d[i - COLS + 1] + 1.4142)
			d[i] = v
	for cy in range(ROWS - 1, -1, -1):
		for cx in range(COLS - 1, -1, -1):
			var i := cy * COLS + cx
			var v := d[i]
			if cx < COLS - 1:
				v = minf(v, d[i + 1] + 1.0)
			if cy < ROWS - 1:
				v = minf(v, d[i + COLS] + 1.0)
				if cx < COLS - 1:
					v = minf(v, d[i + COLS + 1] + 1.4142)
				if cx > 0:
					v = minf(v, d[i + COLS - 1] + 1.4142)
			d[i] = v
	return d


## RGBA image, one pixel per tile:  R = signed distance to the shoreline (water positive, 0.5 = shore),
## G = water depth (0 land, 0.3 shallows, 0.62 river, 1 deep). The water shader smooths it into real coastlines.
static func water_image() -> Image:
	var n := COLS * ROWS
	var water_mask := PackedByteArray()
	var land_mask := PackedByteArray()
	water_mask.resize(n)
	land_mask.resize(n)
	for i in n:
		var w := 1 if int(base[i]) >= SHALLOW else 0
		water_mask[i] = w
		land_mask[i] = 1 - w
	var d_land := _dist(land_mask)
	var d_water := _dist(water_mask)
	var data := PackedByteArray()
	data.resize(n * 4)
	for i in n:
		var t := int(base[i])
		var sd := 0.0
		var depth := 0.0
		if t >= SHALLOW:
			sd = minf(d_land[i], 99.0) - 0.5
			depth = 0.30 if t == SHALLOW else (0.62 if t == RIVER else 1.0)
		else:
			sd = -(minf(d_water[i], 99.0) - 0.5)
		var enc := clampf(sd / SDF_MAX, -1.0, 1.0) * 0.5 + 0.5
		data[i * 4] = int(roundf(enc * 255.0))
		data[i * 4 + 1] = int(roundf(depth * 255.0))
		data[i * 4 + 2] = 0
		data[i * 4 + 3] = 255
	return Image.create_from_data(COLS, ROWS, false, Image.FORMAT_RGBA8, data)
