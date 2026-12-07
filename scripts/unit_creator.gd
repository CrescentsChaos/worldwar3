class_name UnitCreator
extends Control
## UNIT CREATOR (v13): design your own units, buildings (defenses, turrets, mines) and missiles in game, with every detail.
##
##   * start from any existing unit (it supplies the hidden details: flight, turning, drive, weapons ...)
##   * edit the common details in the form, or every key in the JSON box on the right (Apply JSON)
##   * saved to user://data/units/my_units.json, loaded with the other units, shown in the Asset Manager
##     (picture id = the unit id) and in the Nation Builder under "Custom" - tick it there for any nation.
## Custom units are not given to the historic armies.

static var return_scene := "res://scenes/main_menu.tscn"
const KINDS := [["unit", "Unit  (infantry, vehicle, plane, ship)"], ["structure", "Building  (defense, turret, mine)"], ["strategic", "Missile / nuke"]]
const FILES := {"unit": "user://data/units/my_units.json", "structure": "user://data/structures/my_structures.json", "strategic": "user://data/my_missiles.json"}
const TABS_BY := {"unit": ["infantry", "vehicles", "air", "navy"], "structure": ["defenses", "traps"], "strategic": ["strategic"]}
const GOLD := Color(0.96, 0.60, 0.14)
const STR_FIELDS := [["name", "Name"], ["class", "Class text"], ["desc", "Description"], ["specs", "Spec line"], ["sprite", "Picture id (optional)"]]
const NUM_FIELDS := [["cost", "Cost", 0.0, 20000.0, 1.0], ["hp", "Hit points", 1.0, 60000.0, 1.0], ["armor", "Armor", 0.0, 100.0, 1.0],
	["speed", "Speed", 0.0, 900.0, 1.0], ["size", "Size (px)", 4.0, 400.0, 1.0], ["range", "Range", 0.0, 4000.0, 1.0],
	["damage", "Damage", 0.0, 9000.0, 0.1], ["cooldown", "Cooldown (s)", 0.02, 30.0, 0.01], ["deploy_cd", "Deploy delay (s)", 0.0, 60.0, 0.1],
	["splash", "Blast radius", 0.0, 800.0, 1.0], ["pierce", "Armor piercing", 0.0, 100.0, 1.0], ["sight_bonus", "Sight bonus", 0.0, 2000.0, 1.0],
	["ammo", "Ammo (sorties)", 0.0, 500.0, 1.0], ["stealth", "Stealth 0-1", 0.0, 1.0, 0.05], ["ai_tier", "AI value", 0.0, 5.0, 0.1],
	["turn_radius", "Turn radius", 0.0, 600.0, 1.0]]

var _kind := "unit"
var _kind_opt: OptionButton
var _all: Dictionary = {}          # id -> definition (what is in the file)
var _id := ""                      # unit being edited ("" = new, unsaved)
var _d: Dictionary = {}
var _loading := false
var _list: ItemList
var _ids: Array = []
var _tmpl_opt: OptionButton
var _tmpl_ids: Array = []
var _status: Label
var _json: TextEdit
var _icon: TextureRect
var _fields: Dictionary = {}       # key -> control
var _tab_opt: OptionButton
var _role_opt: OptionButton
var _proj_opt: OptionButton
var _roles: Array = []
var _projs: Array = []
var _tg: Dictionary = {}
var _req: Dictionary = {}
var _kami: CheckBox
var _del_btn: Button
var _del_armed := false


func _ready() -> void:
	theme = MilTheme.theme()
	Engine.time_scale = 1.0
	_read_file()
	_build()
	_refresh_list()
	if _ids.is_empty():
		_new_from(str(_tmpl_ids[0]))
	else:
		_load(str(_ids[0]))


func _tabs() -> Array:
	return TABS_BY[_kind]


func _defs() -> Dictionary:
	match _kind:
		"structure": return GameData.structures
		"strategic": return GameData.strategic
	return GameData.units


func _read_file() -> void:
	_all = {}
	if FileAccess.file_exists(str(FILES[_kind])):
		var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(str(FILES[_kind])))
		if typeof(v) == TYPE_DICTIONARY:
			_all = v


func _write_file() -> bool:
	DirAccess.make_dir_recursive_absolute("user://data/units")
	DirAccess.make_dir_recursive_absolute("user://data/structures")
	var f := FileAccess.open(str(FILES[_kind]), FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(_all, " "))
	f.close()
	return true


func _lbl(text: String, pos: Vector2, sz: Vector2, fs: int = 11, col: Color = MilTheme.DIM) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.size = sz
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l


func _btn(text: String, pos: Vector2, sz: Vector2, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.position = pos
	b.size = sz
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 12)
	b.pressed.connect(cb)
	add_child(b)
	return b


func _build() -> void:
	var t := _lbl("UNIT CREATOR", Vector2(0, 10), Vector2(1280, 46), 38, Color(0.93, 0.94, 0.9))
	t.add_theme_font_override("font", MilTheme.font_bold())
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var sub := _lbl("DESIGN YOUR OWN UNIT  //  EVERY DETAIL  //  USE IT IN ANY NATION", Vector2(0, 54), Vector2(1280, 18), 11, GOLD)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_kind_opt = OptionButton.new()
	_kind_opt.position = Vector2(28, 82)
	_kind_opt.size = Vector2(248, 30)
	_kind_opt.focus_mode = Control.FOCUS_NONE
	_kind_opt.add_theme_font_size_override("font_size", 11)
	for k in KINDS:
		_kind_opt.add_item("Make: " + str(k[1]))
	_kind_opt.item_selected.connect(_on_kind)
	add_child(_kind_opt)
	_list = ItemList.new()
	_list.position = Vector2(28, 118)
	_list.size = Vector2(248, 236)
	_list.item_selected.connect(func(i: int): _load(str(_ids[i])))
	add_child(_list)
	_lbl("NEW UNIT STARTS FROM", Vector2(28, 366), Vector2(248, 16), 10)
	_tmpl_opt = OptionButton.new()
	_tmpl_opt.position = Vector2(28, 384)
	_tmpl_opt.size = Vector2(248, 30)
	_tmpl_opt.focus_mode = Control.FOCUS_NONE
	_tmpl_opt.add_theme_font_size_override("font_size", 11)
	add_child(_tmpl_opt)
	_fill_templates()
	_btn("+  NEW UNIT", Vector2(28, 420), Vector2(248, 34), func(): _new_from(str(_tmpl_ids[_tmpl_opt.selected])))
	_btn("DUPLICATE THIS UNIT", Vector2(28, 460), Vector2(248, 30), _on_duplicate)
	_del_btn = _btn("DELETE THIS UNIT", Vector2(28, 496), Vector2(248, 30), _on_delete)
	var how := _lbl("Pick a template (it supplies flight / drive / weapon details), change what you like, SAVE. Put <unit id>.png in the sprites folder for its picture; until then it uses the template's art.",
		Vector2(28, 534), Vector2(248, 90), 11, Color(0.5, 0.54, 0.5))
	how.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	# form
	var sc := ScrollContainer.new()
	sc.position = Vector2(296, 84)
	sc.size = Vector2(574, 540)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(sc)
	var g := GridContainer.new()
	g.columns = 2
	g.custom_minimum_size = Vector2(550, 0)
	g.add_theme_constant_override("h_separation", 12)
	g.add_theme_constant_override("v_separation", 6)
	sc.add_child(g)
	for f in STR_FIELDS:
		_row_label(g, str(f[1]))
		var e := LineEdit.new()
		e.custom_minimum_size = Vector2(340, 28)
		e.text_changed.connect(_on_str.bind(str(f[0])))
		g.add_child(e)
		_fields[str(f[0])] = e
	_row_label(g, "Category")
	_tab_opt = OptionButton.new()
	_tab_opt.custom_minimum_size = Vector2(340, 28)
	_tab_opt.item_selected.connect(func(i: int): _set("tab", _tabs()[i]))
	g.add_child(_tab_opt)
	_fill_tabs()
	_row_label(g, "Role (AI behaviour)")
	_role_opt = OptionButton.new()
	_role_opt.custom_minimum_size = Vector2(340, 28)
	for src in [GameData.units, GameData.structures, GameData.strategic]:
		for uid2 in src:
			var r := str(src[uid2].get("role", ""))
			if r != "" and not _roles.has(r):
				_roles.append(r)
	_roles.sort()
	for r2 in _roles:
		_role_opt.add_item(str(r2))
	_role_opt.item_selected.connect(func(i: int): _set("role", _roles[i]))
	g.add_child(_role_opt)
	_row_label(g, "Projectile")
	_proj_opt = OptionButton.new()
	_proj_opt.custom_minimum_size = Vector2(340, 28)
	_projs = GameData.projectiles.keys()
	_projs.sort()
	for p in _projs:
		_proj_opt.add_item(str(p))
	_proj_opt.item_selected.connect(func(i: int): _set("proj", _projs[i]))
	g.add_child(_proj_opt)
	for f2 in NUM_FIELDS:
		_row_label(g, str(f2[1]))
		var sp := SpinBox.new()
		sp.custom_minimum_size = Vector2(340, 28)
		sp.min_value = float(f2[2])
		sp.max_value = float(f2[3])
		sp.step = float(f2[4])
		sp.value_changed.connect(_on_num.bind(str(f2[0])))
		g.add_child(sp)
		_fields[str(f2[0])] = sp
	_row_label(g, "Can attack")
	var hb := HBoxContainer.new()
	for tg in ["ground", "air"]:
		var c := CheckBox.new()
		c.text = tg
		c.focus_mode = Control.FOCUS_NONE
		c.toggled.connect(_on_targets)
		hb.add_child(c)
		_tg[tg] = c
	_kami = CheckBox.new()
	_kami.text = "kamikaze"
	_kami.focus_mode = Control.FOCUS_NONE
	_kami.toggled.connect(func(on: bool): _set("kamikaze", on))
	hb.add_child(_kami)
	g.add_child(hb)
	_row_label(g, "Needs buildings")
	var fl := HFlowContainer.new()
	fl.custom_minimum_size = Vector2(340, 0)
	for cap in GameData.capabilities:
		var cc := CheckBox.new()
		cc.text = str(GameData.capabilities[cap])
		cc.focus_mode = Control.FOCUS_NONE
		cc.toggled.connect(_on_req)
		fl.add_child(cc)
		_req[str(cap)] = cc
	g.add_child(fl)

	# right: picture + raw JSON
	_icon = TextureRect.new()
	_icon.position = Vector2(884, 84)
	_icon.size = Vector2(110, 70)
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	add_child(_icon)
	_lbl("ALL DETAILS (JSON) - every key.\nEdit, then APPLY JSON.", Vector2(1004, 84), Vector2(250, 40), 11)
	_json = TextEdit.new()
	_json.position = Vector2(880, 162)
	_json.size = Vector2(376, 400)
	_json.add_theme_font_size_override("font_size", 11)
	add_child(_json)
	_btn("APPLY JSON", Vector2(880, 568), Vector2(376, 30), _on_apply_json)

	_btn("<  BACK", Vector2(28, 660), Vector2(120, 40), func(): get_tree().change_scene_to_file(return_scene))
	_status = _lbl("", Vector2(160, 668), Vector2(560, 24), 12, MilTheme.WARN)
	var save := _btn("SAVE UNIT", Vector2(1000, 654), Vector2(256, 46), _on_save)
	save.add_theme_font_size_override("font_size", 14)
	save.add_theme_stylebox_override("normal", MilTheme.box(MilTheme.AMBER, MilTheme.AMBER, 1, 10, 6))
	save.add_theme_stylebox_override("hover", MilTheme.box(MilTheme.AMBER.lightened(0.15), Color.WHITE, 1, 10, 6))
	save.add_theme_color_override("font_color", MilTheme.BG_SOLID)
	save.add_theme_color_override("font_hover_color", MilTheme.BG_SOLID)


func _fill_templates() -> void:
	_tmpl_opt.clear()
	_tmpl_ids = []
	var defs := _defs()
	for uid in defs:
		var u: Dictionary = defs[uid]
		if bool(u.get("custom", false)) or not _tabs().has(str(u.get("tab", ""))):
			continue
		var own := str(u.get("exclusive", ""))
		var tag := "" if own == "" else " (%s)" % str(GameData.factions.get(own, {}).get("name", own))
		_tmpl_ids.append(str(uid))
		_tmpl_opt.add_item(str(u.get("name", uid)) + tag)


func _fill_tabs() -> void:
	_tab_opt.clear()
	for tb in _tabs():
		_tab_opt.add_item(str(tb).capitalize())


func _on_kind(i: int) -> void:
	_kind = str(KINDS[i][0])
	_id = ""
	_read_file()
	_fill_templates()
	_fill_tabs()
	_refresh_list()
	if _ids.is_empty():
		_new_from(str(_tmpl_ids[0]))
	else:
		_load(str(_ids[0]))


func _row_label(g: GridContainer, text: String) -> void:
	var l := Label.new()
	l.text = text
	l.custom_minimum_size = Vector2(170, 28)
	l.add_theme_font_size_override("font_size", 12)
	l.add_theme_color_override("font_color", MilTheme.DIM)
	g.add_child(l)


func _draw() -> void:
	draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(1280, 0), Vector2(1280, 720), Vector2(0, 720)]),
		PackedColorArray([Color(0.055, 0.065, 0.068), Color(0.055, 0.065, 0.068), Color(0.018, 0.022, 0.024), Color(0.018, 0.022, 0.024)]))
	for r in [Rect2(18, 78, 268, 548), Rect2(288, 78, 582, 548), Rect2(870, 78, 396, 548)]:
		draw_style_box(MilTheme.glass(MilTheme.BG, MilTheme.LINE, 14), r)


func _say(t: String, col: Color = MilTheme.WARN) -> void:
	_status.text = t
	_status.add_theme_color_override("font_color", col)


# ------------------------------------------------------------------ data <-> widgets

func _refresh_list() -> void:
	_ids = _all.keys()
	_ids.sort()
	_list.clear()
	for id in _ids:
		_list.add_item(str(_all[id].get("name", id)))
	var i := _ids.find(_id)
	if i >= 0:
		_list.select(i)


func _new_from(tid: String) -> void:
	var src: Dictionary = _defs().get(tid, {})
	_d = src.duplicate(true)
	_d["archetype"] = GameData.archetype_of(src, tid)
	var art := str(src.get("sprite", src.get("sprite_alias", tid)))
	_d["sprite_alias"] = art if (src.has("sprite") or src.has("sprite_alias")) else tid
	if _kind != "unit":
		_d["sprite_alias"] = str(src.get("sprite", tid))
	for k in ["exclusive", "replaces", "id", "sprite", "banned", "faction"]:
		_d.erase(k)
	_d["name"] = "New " + str(src.get("name", "Unit"))
	_d["custom"] = true
	_id = ""
	_list.deselect_all()
	_sync()
	_say("New unit based on %s. Edit it, then SAVE." % str(src.get("name", tid)), MilTheme.GOOD)


func _load(id: String) -> void:
	_id = id
	_d = (_all[id] as Dictionary).duplicate(true)
	_sync()
	_say("")


func _sync() -> void:
	_loading = true
	for f in STR_FIELDS:
		(_fields[str(f[0])] as LineEdit).text = str(_d.get(str(f[0]), ""))
	for f2 in NUM_FIELDS:
		(_fields[str(f2[0])] as SpinBox).set_value_no_signal(float(_d.get(str(f2[0]), 0.0)))
	_tab_opt.select(maxi(_tabs().find(str(_d.get("tab", _tabs()[0]))), 0))
	_role_opt.select(maxi(_roles.find(str(_d.get("role", ""))), 0))
	_proj_opt.select(maxi(_projs.find(str(_d.get("proj", ""))), 0))
	var tg: Array = _d.get("targets", [])
	for k in _tg:
		(_tg[k] as CheckBox).set_pressed_no_signal(tg.has(k))
	_kami.set_pressed_no_signal(bool(_d.get("kamikaze", false)))
	var rq: Array = GameData.requirements(_d)
	for k2 in _req:
		(_req[k2] as CheckBox).set_pressed_no_signal(rq.has(k2))
	_loading = false
	_json_out()


func _json_out() -> void:
	_json.text = JSON.stringify(_d, "  ")
	var art := str(_d.get("sprite", _id if _id != "" else _d.get("sprite_alias", "")))
	_icon.texture = SpriteLib.get_texture(art, str(_d.get("shape", "box")))


func _set(key: StringName, v: Variant) -> bool:
	if _loading:
		return false

	_d[key] = v
	_json_out()
	return true


func _on_str(t: String, key: String) -> void:
	if _loading:
		return
	if t == "" and key != "name":
		_d.erase(key)
	else:
		_d[key] = t
	_json_out()


func _on_num(v: float, key: String) -> void:
	if _loading:
		return
	if v == 0.0 and not _d.has(key):
		return
	_d[key] = v
	_json_out()


func _on_targets(_on: bool) -> void:
	var out: Array = []
	for k in _tg:
		if (_tg[k] as CheckBox).button_pressed:
			out.append(k)
	_set("targets", out)


func _on_req(_on: bool) -> void:
	var out: Array = []
	for k in _req:
		if (_req[k] as CheckBox).button_pressed:
			out.append(k)
	if _loading:
		return
	if out.is_empty():
		_d.erase("requires")
	else:
		_d["requires"] = out
	_json_out()


func _on_apply_json() -> void:
	var v: Variant = JSON.parse_string(_json.text)
	if typeof(v) != TYPE_DICTIONARY:
		_say("That is not valid JSON (check commas and quotes).", MilTheme.BAD)
		return
	_d = v
	_d["custom"] = true
	_sync()
	_say("JSON applied.", MilTheme.GOOD)


# ------------------------------------------------------------------ save / delete

func _slug(s: String) -> String:
	var out := ""
	for ch in s.to_lower():
		var c: String = ch
		if (c >= "a" and c <= "z") or (c >= "0" and c <= "9"):
			out += c
		elif not out.ends_with("_"):
			out += "_"
	out = out.trim_prefix("_").trim_suffix("_")
	return out if out != "" else "unit"


func _on_save() -> void:
	var nm := str(_d.get("name", "")).strip_edges()
	if nm == "":
		_say("Give the unit a name.")
		return
	if _id == "":
		var base := "my_" + _slug(nm)
		_id = base
		var k := 2
		while GameData.units.has(_id) or GameData.structures.has(_id) or GameData.strategic.has(_id) or _all.has(_id):
			_id = "%s_%d" % [base, k]
			k += 1
	_d["custom"] = true
	_all[_id] = _d.duplicate(true)
	if not _write_file():
		_say("Could not write user://data/units/ .", MilTheme.BAD)
		return
	GameData.reload()
	_refresh_list()
	_say("Saved '%s' (id: %s). Tick it in the Nation Builder." % [nm, _id], MilTheme.GOOD)
	_json_out()


func _on_duplicate() -> void:
	_id = ""
	_d["name"] = str(_d.get("name", "Unit")) + " 2"
	_list.deselect_all()
	_sync()
	_say("Copy made - SAVE to keep it.", MilTheme.GOOD)


func _on_delete() -> void:
	if _id == "" or not _all.has(_id):
		_say("Not saved yet - nothing to delete.")
		return
	if not _del_armed:
		_del_armed = true
		_del_btn.text = "CLICK AGAIN TO DELETE"
		get_tree().create_timer(3.0).timeout.connect(func():
			if is_instance_valid(self):
				_del_armed = false
				_del_btn.text = "DELETE THIS UNIT")
		return
	_all.erase(_id)
	_write_file()
	GameData.reload()
	_del_armed = false
	_del_btn.text = "DELETE THIS UNIT"
	_id = ""
	_refresh_list()
	if _ids.is_empty():
		_new_from(str(_tmpl_ids[0]))
	else:
		_load(str(_ids[0]))
	_say("Unit deleted.", MilTheme.GOOD)


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE and not _json.has_focus():
		get_tree().change_scene_to_file(return_scene)
		get_viewport().set_input_as_handled()
