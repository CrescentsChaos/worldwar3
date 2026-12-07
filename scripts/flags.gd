class_name Flags
extends RefCounted
## Team flags. Every army (data/factions/<id>.json) gets a flag, drawn from plain shapes so no image is needed.
## Drop a PNG at  res://assets/flags/<faction_id>.png  (or user://flags/<faction_id>.png) and it replaces the drawn one.
##
##   Flags.draw(ci, rect, faction_id, team)                  flat flag
##   Flags.draw_waving(ci, rect, faction_id, time, team)     flag that ripples in the wind (capitals)
##   Flags.faction_of(team)                                  faction id of a team ("" = generic army)
##   Flags.short_name(faction_id)                            short label for tight places

const NAMES := {
	"us_army": "USA", "british_army": "UK", "french_army": "FRA", "italian_army": "ITA",
	"wehrmacht": "GER", "russian_gf": "RUS", "red_army": "USSR", "ija": "JPN",
}
const NAVY := Color(0.05, 0.12, 0.38)
const RED := Color(0.78, 0.10, 0.14)
const WHITE := Color(0.96, 0.96, 0.94)
const GOLD := Color(0.98, 0.80, 0.16)

static var _tex_cache: Dictionary = {}


static func faction_of(team: int) -> String:
	return str(GameData.team_faction[clampi(team, 0, 1)])


static func short_name(fid: String) -> String:
	if NAMES.has(fid):
		return str(NAMES[fid])
	var fac: Dictionary = GameData.factions.get(fid, {})
	var sn := str(fac.get("short", ""))
	return sn.to_upper().substr(0, 4) if sn != "" else "ARMY"


static func _custom_tex(fid: String) -> Texture2D:
	if fid == "":
		return null
	if _tex_cache.has(fid):
		return _tex_cache[fid]
	var tex: Texture2D = null
	for p in ["user://flags/%s.png" % fid, "res://assets/flags/%s.png" % fid]:
		if FileAccess.file_exists(p):
			var img := Image.load_from_file(p)
			if img != null and not img.is_empty():
				tex = SpriteLib.mip_texture(img)
				break
	_tex_cache[fid] = tex
	return tex


static func draw(ci: CanvasItem, r: Rect2, fid: String, team: int = 0) -> void:
	var tex := _custom_tex(fid)
	if tex != null:
		ci.draw_texture_rect(tex, r, false)
	else:
		_strip(ci, r, r, fid, team, 1.0)
	ci.draw_rect(r, Color(0, 0, 0, 0.6), false, 1.0)


## Flag whose cloth ripples: vertical strips that shift up / down along a travelling sine wave (free end waves most).
static func draw_waving(ci: CanvasItem, r: Rect2, fid: String, t: float, team: int = 0) -> void:
	var tex := _custom_tex(fid)
	var strips := 14
	var sw := r.size.x / float(strips)
	for i in strips:
		var k := float(i) / float(strips - 1)
		var dy := sin(t * 5.0 - k * 5.5) * r.size.y * 0.10 * k
		var shade := 1.0 + cos(t * 5.0 - k * 5.5) * 0.07 * k
		var s := Rect2(r.position.x + sw * float(i), r.position.y + dy, sw + 0.7, r.size.y)
		if tex != null:
			var src := Rect2(tex.get_width() * float(i) / float(strips), 0.0, tex.get_width() / float(strips), tex.get_height())
			ci.draw_texture_rect_region(tex, s, src, Color(shade, shade, shade, 1.0))
		else:
			_strip(ci, r, s, fid, team, shade)
	# pole + gold finial
	ci.draw_line(r.position + Vector2(0, -r.size.y * 0.15), r.position + Vector2(0, r.size.y * 3.4), Color(0.82, 0.82, 0.78), maxf(1.5, r.size.y * 0.12))
	ci.draw_circle(r.position + Vector2(0, -r.size.y * 0.15), maxf(1.6, r.size.y * 0.13), GOLD)


# ------------------------------------------------------------------ cloth

## Draws the part of the flag `full` that falls inside the vertical strip `s` (s == full for a flat flag).
static func _strip(ci: CanvasItem, full: Rect2, s: Rect2, fid: String, team: int, shade: float) -> void:
	var u0 := (s.position.x - full.position.x) / full.size.x
	var u1 := (s.end.x - full.position.x) / full.size.x
	var oy := s.position.y
	var h := full.size.y
	var w := full.size.x
	for op in _ops(fid, team):
		var col: Color = op["c"]
		col = Color(col.r * shade, col.g * shade, col.b * shade, col.a)
		match str(op["k"]):
			"rect":
				var lo := maxf(float(op["x0"]), u0)
				var hi := minf(float(op["x1"]), u1)
				if hi > lo:
					ci.draw_rect(Rect2(full.position.x + lo * w, oy + float(op["y0"]) * h, (hi - lo) * w, (float(op["y1"]) - float(op["y0"])) * h), col)
			"diag":
				# a band along the flag's diagonal (dir +1 = top-left to bottom-right, -1 = bottom-left to top-right)
				var d: float = op["dir"]
				var th: float = float(op["t"]) * h
				var ya := (u0 if d > 0.0 else 1.0 - u0) * h
				var yb := (u1 if d > 0.0 else 1.0 - u1) * h
				var x0 := full.position.x + u0 * w
				var x1 := full.position.x + u1 * w
				var pts := PackedVector2Array([Vector2(x0, oy + ya - th), Vector2(x1, oy + yb - th), Vector2(x1, oy + yb + th), Vector2(x0, oy + ya + th)])
				# keep inside the cloth
				for i in pts.size():
					pts[i] = Vector2(pts[i].x, clampf(pts[i].y, oy, oy + h))
				ci.draw_colored_polygon(pts, col)
			"disc", "star", "cross", "dot":
				var ex: float = op["x"]
				var rad: float = float(op["r"]) * h
				if ex + rad / w < u0 or ex - rad / w > u1:
					continue
				var c := Vector2(full.position.x + ex * w, oy + float(op["y"]) * h)
				match str(op["k"]):
					"disc", "dot":
						ci.draw_circle(c, rad, col)
					"star":
						_star(ci, c, rad, col)
					"cross":
						ci.draw_rect(Rect2(c - Vector2(rad, rad * 0.3), Vector2(rad * 2.0, rad * 0.6)), col)
						ci.draw_rect(Rect2(c - Vector2(rad * 0.3, rad), Vector2(rad * 0.6, rad * 2.0)), col)


static func _star(ci: CanvasItem, c: Vector2, rad: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		var a := -PI * 0.5 + float(i) * PI / 5.0
		var rr := rad if i % 2 == 0 else rad * 0.42
		pts.append(c + Vector2(cos(a), sin(a)) * rr)
	ci.draw_colored_polygon(pts, col)


static func _rect(x0: float, x1: float, y0: float, y1: float, c: Color) -> Dictionary:
	return {"k": "rect", "x0": x0, "x1": x1, "y0": y0, "y1": y1, "c": c}


static func _vbands(a: Color, b: Color, c: Color) -> Array:
	return [_rect(0.0, 1.0 / 3.0, 0, 1, a), _rect(1.0 / 3.0, 2.0 / 3.0, 0, 1, b), _rect(2.0 / 3.0, 1.0, 0, 1, c)]


static func _hbands(a: Color, b: Color, c: Color) -> Array:
	return [_rect(0, 1, 0.0, 1.0 / 3.0, a), _rect(0, 1, 1.0 / 3.0, 2.0 / 3.0, b), _rect(0, 1, 2.0 / 3.0, 1.0, c)]


## Flag of a nation made in the nation builder: {pattern: solid|hbands|vbands|cross|diag, c1, c2, c3, emblem: none|star|disc|cross, ec}.
static func custom_ops(fd: Dictionary) -> Array:
	var c1 := Color.from_string(str(fd.get("c1", "#2a4a8a")), Color(0.16, 0.29, 0.54))
	var c2 := Color.from_string(str(fd.get("c2", "#f2f2ee")), WHITE)
	var c3 := Color.from_string(str(fd.get("c3", "#b8202a")), RED)
	var ec := Color.from_string(str(fd.get("ec", "#f5c518")), GOLD)
	var ops: Array = []
	match str(fd.get("pattern", "hbands")):
		"solid":
			ops.append(_rect(0, 1, 0, 1, c1))
		"vbands":
			ops = _vbands(c1, c2, c3)
		"cross":
			ops = [_rect(0, 1, 0, 1, c1), _rect(0, 1, 0.38, 0.62, c2), _rect(0.24, 0.48, 0, 1, c2),
				_rect(0, 1, 0.45, 0.55, c3), _rect(0.31, 0.41, 0, 1, c3)]
		"diag":
			ops = [_rect(0, 1, 0, 1, c1), {"k": "diag", "dir": 1.0, "t": 0.26, "c": c2}, {"k": "diag", "dir": 1.0, "t": 0.10, "c": c3}]
		_:
			ops = _hbands(c1, c2, c3)
	match str(fd.get("emblem", "star")):
		"star":
			ops.append({"k": "star", "x": 0.5, "y": 0.5, "r": 0.24, "c": ec})
		"disc":
			ops.append({"k": "disc", "x": 0.5, "y": 0.5, "r": 0.22, "c": ec})
		"cross":
			ops.append({"k": "cross", "x": 0.5, "y": 0.5, "r": 0.22, "c": ec})
	return ops


## Draw operations in painting order, in flag units (x across 0..1, y down 0..1, radii relative to the flag height).
static func _ops(fid: String, team: int) -> Array:
	match fid:
		"us_army":
			var us: Array = []
			for i in 7:
				us.append(_rect(0, 1, float(i) / 7.0, float(i + 1) / 7.0, RED if i % 2 == 0 else WHITE))
			us.append(_rect(0, 0.42, 0, 4.0 / 7.0, NAVY))
			for row in 3:
				for col in 4:
					us.append({"k": "dot", "x": 0.07 + float(col) * 0.09, "y": 0.10 + float(row) * 0.14, "r": 0.045, "c": WHITE})
			return us
		"british_army":
			return [_rect(0, 1, 0, 1, NAVY),
				{"k": "diag", "dir": 1.0, "t": 0.11, "c": WHITE}, {"k": "diag", "dir": -1.0, "t": 0.11, "c": WHITE},
				{"k": "diag", "dir": 1.0, "t": 0.045, "c": RED}, {"k": "diag", "dir": -1.0, "t": 0.045, "c": RED},
				_rect(0, 1, 0.36, 0.64, WHITE), _rect(0.40, 0.60, 0, 1, WHITE),
				_rect(0, 1, 0.44, 0.56, RED), _rect(0.44, 0.56, 0, 1, RED)]
		"french_army":
			return _vbands(Color(0.0, 0.14, 0.58), WHITE, Color(0.93, 0.16, 0.22))
		"italian_army":
			return _vbands(Color(0.0, 0.57, 0.27), WHITE, Color(0.81, 0.17, 0.20))
		"wehrmacht":
			var de := _hbands(Color(0.08, 0.08, 0.08), WHITE, Color(0.75, 0.10, 0.12))
			de.append({"k": "cross", "x": 0.5, "y": 0.5, "r": 0.20, "c": Color(0.04, 0.04, 0.04)})
			return de
		"russian_gf":
			return _hbands(WHITE, Color(0.0, 0.22, 0.65), Color(0.84, 0.17, 0.12))
		"red_army":
			return [_rect(0, 1, 0, 1, Color(0.80, 0.05, 0.07)), {"k": "star", "x": 0.26, "y": 0.30, "r": 0.24, "c": GOLD}]
		"ija":
			return [_rect(0, 1, 0, 1, WHITE), {"k": "disc", "x": 0.5, "y": 0.5, "r": 0.30, "c": Color(0.74, 0.0, 0.18)}]
	var cf: Dictionary = GameData.factions.get(fid, {})
	var fd: Dictionary = cf.get("flag", {})
	if not fd.is_empty():
		return custom_ops(fd)
	var tc := SpriteLib.team_color(team)
	return [_rect(0, 1, 0, 1, tc.darkened(0.3)), _rect(0, 1, 0, 0.16, tc.lightened(0.15)), _rect(0, 1, 0.84, 1, tc.lightened(0.15)),
		{"k": "star", "x": 0.5, "y": 0.5, "r": 0.26, "c": Color(1, 1, 1, 0.92)}]
