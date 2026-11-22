class_name Scoreboard
extends Control
## Battle report: both armies side by side. Shown with TAB (or by clicking the clock) during the fight and as the
## summary on the victory / defeat screen. Every number comes from Battle.stats and the live battle state.

var battle = null                 # Battle (untyped: avoids a circular type reference)
var own_bg := true                # draw the dark panel itself (off when it sits inside another panel)
var _t := 0.0
const ROW_H := 23.0
const HEAD_H := 112.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(740, 448)
	size = custom_minimum_size


func _process(delta: float) -> void:
	_t += delta
	if visible and _t >= 0.25:
		_t = 0.0
		queue_redraw()


func refresh() -> void:
	queue_redraw()


# ------------------------------------------------------------------ data

static func _fmt(v: float) -> String:
	var n := int(roundf(v))
	var neg := n < 0
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if neg else "") + s + out


func _army_name(t: int) -> String:
	var f: Dictionary = GameData.faction_def(t)
	return str(f.get("name", "Generic Army")) if not f.is_empty() else "Generic Army"


func _row_data(t: int) -> Dictionary:
	var b = battle
	var st: Dictionary = b.stats[t]
	var kills := int(st.get("k_inf", 0)) + int(st.get("k_veh", 0)) + int(st.get("k_air", 0)) + int(st.get("k_sea", 0)) + int(st.get("k_bld", 0))
	var lost := int(st.get("lost_u", 0)) + int(st.get("lost_b", 0))
	return {
		"money": float(b.money[t]), "income": float(b.income_rate(t)),
		"army": b.unit_count(t, false), "cap": int(GameData.settings.get("unit_cap", 90)),
		"zones": b.sector_owner_count(t), "bld": b.nat_alive(t), "bld0": maxi(int(b.nat_start[t]), b.nat_alive(t)),
		"kills": kills, "lost": lost, "kd": float(kills) / float(maxi(lost, 1)),
		"inf": int(st.get("k_inf", 0)), "veh": int(st.get("k_veh", 0)), "air": int(st.get("k_air", 0)),
		"sea": int(st.get("k_sea", 0)), "kb": int(st.get("k_bld", 0)),
		"lost_u": int(st.get("lost_u", 0)), "lost_b": int(st.get("lost_b", 0)),
		"dmg": float(st.get("dmg", 0.0)), "worth_k": float(st.get("worth_k", 0.0)), "worth_l": float(st.get("worth_l", 0.0)),
		"spent": float(st.get("spent", 0.0)), "earned": float(st.get("earned", 0.0)), "bounty": float(st.get("bounty", 0.0)),
		"launched": int(b.launched[t]), "shot": int(b.intercepted[t]),
	}


## [label, left text, right text, left number, right number, kind]  kind: "hi" higher wins, "lo" lower wins, "" no bar
func _rows(l: Dictionary, r: Dictionary) -> Array:
	return [
		["FUNDS", "$ " + _fmt(l["money"]), "$ " + _fmt(r["money"]), l["money"], r["money"], "hi"],
		["INCOME / SEC", "+%.1f" % l["income"], "+%.1f" % r["income"], l["income"], r["income"], "hi"],
		["ARMY SIZE", "%d / %d" % [l["army"], l["cap"]], "%d / %d" % [r["army"], r["cap"]], float(l["army"]), float(r["army"]), "hi"],
		["ZONES HELD", str(l["zones"]), str(r["zones"]), float(l["zones"]), float(r["zones"]), "hi"],
		["BUILDINGS STANDING", "%d / %d" % [l["bld"], l["bld0"]], "%d / %d" % [r["bld"], r["bld0"]], float(l["bld"]), float(r["bld"]), "hi"],
		["ENEMIES DESTROYED", str(l["kills"]), str(r["kills"]), float(l["kills"]), float(r["kills"]), "hi"],
		["  INF  VEH  AIR  SHIP  BLDG", "%d  %d  %d  %d  %d" % [l["inf"], l["veh"], l["air"], l["sea"], l["kb"]], "%d  %d  %d  %d  %d" % [r["inf"], r["veh"], r["air"], r["sea"], r["kb"]], 0.0, 0.0, ""],
		["LOSSES  (UNITS + BLDGS)", "%d + %d" % [l["lost_u"], l["lost_b"]], "%d + %d" % [r["lost_u"], r["lost_b"]], float(l["lost"]), float(r["lost"]), "lo"],
		["KILL / LOSS RATIO", "%.2f" % l["kd"], "%.2f" % r["kd"], l["kd"], r["kd"], "hi"],
		["DAMAGE DEALT", _fmt(l["dmg"]), _fmt(r["dmg"]), l["dmg"], r["dmg"], "hi"],
		["ENEMY VALUE DESTROYED", "$ " + _fmt(l["worth_k"]), "$ " + _fmt(r["worth_k"]), l["worth_k"], r["worth_k"], "hi"],
		["SPENT  /  EARNED", "$%s / $%s" % [_fmt(l["spent"]), _fmt(l["earned"])], "$%s / $%s" % [_fmt(r["spent"]), _fmt(r["earned"])], l["spent"], r["spent"], "hi"],
		["MISSILES  FIRED / SHOT DOWN", "%d / %d" % [l["launched"], l["shot"]], "%d / %d" % [r["launched"], r["shot"]], float(l["launched"]), float(r["launched"]), "hi"],
	]


# ------------------------------------------------------------------ drawing

func _text(font: Font, x: float, y: float, w: float, s: String, fs: int, col: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(font, Vector2(x + 1.0, y + 1.0), s, align, w, fs, Color(0, 0, 0, 0.7))
	draw_string(font, Vector2(x, y), s, align, w, fs, col)


func _draw() -> void:
	if battle == null:
		return
	var w := size.x
	var cx := w * 0.5
	if own_bg:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.035, 0.038, 0.97))
		draw_rect(Rect2(Vector2.ZERO, size), MilTheme.LINE_HI, false, 1.0)
	var bold := MilTheme.font_bold()
	var mono := MilTheme.font_mono()
	var ui := MilTheme.font_ui()
	var data: Array = [_row_data(0), _row_data(1)]
	# ---- header: flags, army names, capital health
	for t in 2:
		var left := t == 0
		var col := SpriteLib.team_color(t)
		var fid := Flags.faction_of(t)
		var fx := 14.0 if left else w - 14.0 - 76.0
		Flags.draw(self, Rect2(fx, 12.0, 76.0, 50.0), fid, t)
		var tx := fx + 76.0 + 12.0 if left else 14.0
		var tw := cx - 110.0 - tx if left else fx - 12.0 - 14.0
		var al := HORIZONTAL_ALIGNMENT_LEFT if left else HORIZONTAL_ALIGNMENT_RIGHT
		_text(bold, tx if left else 14.0, 34.0, tw, _army_name(t).to_upper(), 20, col.lightened(0.45), al)
		var strat := str(GameData.strategy_def(t).get("name", ""))
		var role := "YOU" if t == 0 else "ENEMY"
		_text(ui, tx if left else 14.0, 52.0, tw, role + ("  -  " + strat if strat != "" else ""), 12, MilTheme.DIM, al)
		# capital integrity: smooth bar
		var bx := 14.0 if left else cx + 96.0
		var bw := cx - 96.0 - 14.0
		var by := 74.0
		draw_rect(Rect2(bx, by, bw, 14.0), Color(0, 0, 0, 0.7))
		var hq = battle.bases[t]
		var txt := "CAPITAL DESTROYED"
		if hq != null and is_instance_valid(hq):
			var frac := clampf(hq.hp / maxf(hq.max_hp, 1.0), 0.0, 1.0)
			var fw := (bw - 2.0) * frac
			var fxp := bx + 1.0 if left else bx + 1.0 + (bw - 2.0 - fw)
			draw_rect(Rect2(fxp, by + 1.0, fw, 12.0), Color(Combatant.hp_color(frac), 0.92))
			draw_rect(Rect2(fxp, by + 1.0, fw, 3.0), Color(1, 1, 1, 0.18))
			txt = "CAPITAL  %d / %d" % [int(maxf(hq.hp, 0.0)), int(hq.max_hp)]
		draw_rect(Rect2(bx, by, bw, 14.0), MilTheme.LINE, false, 1.0)
		_text(mono, bx, by + 11.5, bw, txt, 10, Color(1, 1, 1, 0.95), HORIZONTAL_ALIGNMENT_CENTER)
	# centre: clock + map
	var el := int(battle.elapsed)
	_text(mono, cx - 80.0, 38.0, 160.0, "%02d:%02d" % [el / 60, el % 60], 26, MilTheme.TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	var mname := str(GameData.maps.get(battle.map_id, {}).get("name", battle.map_id)).to_upper()
	_text(ui, cx - 90.0, 56.0, 180.0, "%s  -  %s" % [mname, str(battle.difficulty).to_upper()], 10, MilTheme.DIM, HORIZONTAL_ALIGNMENT_CENTER)
	_text(bold, cx - 90.0, 86.0, 180.0, "BATTLE REPORT", 12, MilTheme.AMBER, HORIZONTAL_ALIGNMENT_CENTER)
	draw_line(Vector2(14, HEAD_H - 8.0), Vector2(w - 14.0, HEAD_H - 8.0), MilTheme.LINE, 1.0)
	# ---- rows
	var rows := _rows(data[0], data[1])
	var maxlen := cx - 100.0 - 14.0
	var y := HEAD_H + 6.0
	for row in rows:
		var kind: String = row[5]
		var ln: float = row[3]
		var rn: float = row[4]
		var lwin := false
		var rwin := false
		if kind == "hi":
			lwin = ln > rn
			rwin = rn > ln
		elif kind == "lo":
			lwin = ln < rn
			rwin = rn < ln
		var lc := SpriteLib.team_color(0).lightened(0.55) if lwin else MilTheme.TEXT
		var rc := SpriteLib.team_color(1).lightened(0.55) if rwin else MilTheme.TEXT
		if kind == "":
			lc = MilTheme.DIM
			rc = MilTheme.DIM
		var fs := 15 if kind != "" else 12
		_text(mono, 14.0, y + 13.0, cx - 104.0 - 14.0, str(row[1]), fs, lc, HORIZONTAL_ALIGNMENT_RIGHT)
		_text(mono, cx + 104.0, y + 13.0, cx - 104.0 - 14.0, str(row[2]), fs, rc, HORIZONTAL_ALIGNMENT_LEFT)
		_text(ui, cx - 98.0, y + 12.0, 196.0, str(row[0]), 10, MilTheme.DIM, HORIZONTAL_ALIGNMENT_CENTER)
		if kind != "" and (ln > 0.0 or rn > 0.0):
			var mx := maxf(maxf(ln, rn), 0.0001)
			var ll := maxlen * clampf(ln / mx, 0.0, 1.0)
			var rl := maxlen * clampf(rn / mx, 0.0, 1.0)
			var yb := y + ROW_H - 5.0
			draw_rect(Rect2(cx - 100.0 - ll, yb, ll, 2.5), Color(SpriteLib.team_color(0), 0.9 if lwin else 0.5))
			draw_rect(Rect2(cx + 100.0, yb, rl, 2.5), Color(SpriteLib.team_color(1), 0.9 if rwin else 0.5))
		y += ROW_H
	_text(ui, 14.0, size.y - 8.0, w - 28.0, "Brighter number = ahead.  TAB or click the clock to close.", 10, MilTheme.DIM, HORIZONTAL_ALIGNMENT_CENTER)
