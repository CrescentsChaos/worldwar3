class_name NationBuilder
extends Control
## NATION BUILDER (v13): make your own army in game.
##
##   * pick exactly which units, defenses and missiles the nation can build - from EVERY army (the B-2A from the US, a
##     Tiger from Germany, an Su-34 from Russia ...) or from the shared generic roster
##   * rename / re-price / re-balance any item (cost, HP, damage, speed) for this nation only
##   * name, flag (pattern, colours, emblem), economy (income / starting money), AI play style, free starting forces
##   * saved as  user://nations/<id>.json  - it then appears in the briefing screen next to the historic armies and can
##     be chosen for you AND for the enemy. Copy the file to share a nation.
##
## The screen is drawn for 1280 x 720 like every menu (the engine scales it to the window).

## Where BACK goes, and which nation to open first (set by the screen that opens the builder).
static var return_scene := "res://scenes/main_menu.tscn"
static var open_id := ""

const PREVIEW_ID := "custom__preview"
const GOLD := Color(0.96, 0.60, 0.14)
const TAB_IDS := ["infantry", "vehicles", "air", "navy", "defenses", "traps", "strategic"]
const PATTERNS := [["hbands", "Horizontal bands"], ["vbands", "Vertical bands"], ["cross", "Nordic cross"], ["diag", "Diagonal"], ["solid", "Solid colour"]]
const EMBLEMS := [["star", "Star"], ["disc", "Disc"], ["cross", "Cross"], ["none", "No emblem"]]
const STYLES := [["balanced", "Balanced"], ["offense", "Offensive"], ["defense", "Defensive"], ["air", "Air power"],
	["naval", "Naval"], ["missile", "Missiles"], ["infantry", "Infantry"]]
const FIELDS := [["cost", "Cost", 0.0, 20000.0, 1.0], ["hp", "Hit points", 1.0, 60000.0, 1.0],
	["damage", "Damage", 0.0, 9000.0, 0.1], ["speed", "Speed", 0.0, 900.0, 1.0]]

var _nid := ""                       # file id of the nation being edited ("" = not saved yet)
var _n: Dictionary = {}
var _tab := "infantry"
var _loading := false                # true while widgets are filled from data (their signals are ignored)
var _sel_kind := ""
var _sel_id := ""
var _del_armed := false

var _nation_ids: Array = []
var _army_ids: Array = []            # "_shared", then army ids (parallel to _army_opt items from index 1)
var _template_ids: Array = []
var _list: ItemList
var _template_opt: OptionButton
var _tab_group := ButtonGroup.new()
var _tab_btns: Dictionary = {}
var _army_opt: OptionButton
var _search: LineEdit
var _tree: Tree
var _count_label: Label
var _status: Label
var _del_btn: Button
var _name_edit: LineEdit
var _tag_edit: LineEdit
var _short_edit: LineEdit
var _desc_edit: LineEdit
var _style_opt: OptionButton
var _income: HSlider
var _money: HSlider
var _income_lbl: Label
var _money_lbl: Label
var _flag_prev: FlagRect
var _pat_opt: OptionButton
var _emb_opt: OptionButton
var _col_btns: Dictionary = {}
var _sel_title: Label
var _f_name: LineEdit
var _spins: Dictionary = {}
var _start_spin: SpinBox
var _info: RichTextLabel


func _ready() -> void:
	theme = MilTheme.theme()
	Engine.time_scale = 1.0
	get_tree().paused = false
	Sfx.play_music("music_menu")
	_build()
	_refresh_nation_list()
	if open_id != "" and _nation_ids.has(open_id):
		_load_nation(open_id)
	elif not _nation_ids.is_empty():
		_load_nation(str(_nation_ids[0]))
	else:
		_n = GameData.new_nation("")
		_nid = ""
		_sync_widgets()
		_rebuild_tree()
	open_id = ""


func _exit_tree() -> void:
	GameData.factions.erase(PREVIEW_ID)


# ------------------------------------------------------------------ widget helpers

func _lbl(text: String, pos: Vector2, sz: Vector2, fs: int = 12, col: Color = MilTheme.DIM) -> Label:
	var l := MilTheme.caption(text, pos, sz, col, fs)
	add_child(l)
	return l


func _plain(text: String, pos: Vector2, sz: Vector2, fs: int = 12, col: Color = MilTheme.DIM) -> Label:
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


func _line(pos: Vector2, sz: Vector2, cb: Callable, maxlen: int = 60) -> LineEdit:
	var e := LineEdit.new()
	e.position = pos
	e.size = sz
	e.max_length = maxlen
	e.add_theme_font_size_override("font_size", 13)
	e.text_changed.connect(cb)
	add_child(e)
	return e


func _opt(pos: Vector2, sz: Vector2, items: Array, cb: Callable) -> OptionButton:
	var o := OptionButton.new()
	o.position = pos
	o.size = sz
	o.focus_mode = Control.FOCUS_NONE
	o.add_theme_font_size_override("font_size", 12)
	for it in items:
		o.add_item(str(it))
	o.item_selected.connect(cb)
	add_child(o)
	return o


func _slider(pos: Vector2, sz: Vector2, cb: Callable) -> HSlider:
	var s := HSlider.new()
	s.position = pos
	s.size = sz
	s.min_value = 0.5
	s.max_value = 1.5
	s.step = 0.05
	s.value = 1.0
	s.focus_mode = Control.FOCUS_NONE
	s.value_changed.connect(cb)
	add_child(s)
	return s


func _color_btn(key: String, pos: Vector2) -> ColorPickerButton:
	var c := ColorPickerButton.new()
	c.position = pos
	c.size = Vector2(36, 26)
	c.edit_alpha = false
	c.focus_mode = Control.FOCUS_NONE
	c.color_changed.connect(_on_color.bind(key))
	add_child(c)
	_col_btns[key] = c
	return c


# ------------------------------------------------------------------ layout

func _build() -> void:
	var title := _plain("NATION BUILDER", Vector2(0, 10), Vector2(1280, 46), 38, Color(0.93, 0.94, 0.9))
	title.add_theme_font_override("font", MilTheme.font_bold())
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var sub := _plain("CHOOSE THE UNITS  //  NAME IT  //  DESIGN THE FLAG  //  FIGHT WITH IT OR AGAINST IT", Vector2(0, 54), Vector2(1280, 18), 11, GOLD)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	# --- left: saved nations
	_lbl("YOUR NATIONS", Vector2(28, 84), Vector2(240, 18), 12, GOLD)
	_list = ItemList.new()
	_list.position = Vector2(28, 106)
	_list.size = Vector2(248, 232)
	_list.item_selected.connect(_on_list_selected)
	add_child(_list)
	_lbl("NEW NATION STARTS FROM", Vector2(28, 350), Vector2(248, 16), 10)
	_template_opt = OptionButton.new()
	_template_opt.position = Vector2(28, 368)
	_template_opt.size = Vector2(248, 32)
	_template_opt.focus_mode = Control.FOCUS_NONE
	_template_opt.add_theme_font_size_override("font_size", 12)
	_template_ids = ["_blank", ""]
	_template_opt.add_item("Blank - I pick everything")
	_template_opt.add_item("Generic army (shared units)")
	for fid in GameData.factions:
		if GameData.is_custom_faction(str(fid)):
			continue
		_template_ids.append(str(fid))
		_template_opt.add_item(str(GameData.factions[fid].get("name", fid)))
	add_child(_template_opt)
	_btn("+  NEW NATION", Vector2(28, 408), Vector2(248, 34), _on_new)
	_btn("DUPLICATE THIS NATION", Vector2(28, 448), Vector2(248, 32), _on_duplicate)
	_del_btn = _btn("DELETE THIS NATION", Vector2(28, 486), Vector2(248, 32), _on_delete)
	var how := _plain("Tick a row to add it. Double-click a row to tick / untick it. Click a row to rename or re-balance it on the right. Nations are files in user://nations/.",
		Vector2(28, 528), Vector2(248, 92), 11, Color(0.5, 0.54, 0.5))
	how.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	# --- middle: the item picker
	var x0 := 296.0
	var tx := x0
	for t in GameData.tabs:
		var tid := str(t.get("id", ""))
		if not TAB_IDS.has(tid):
			continue
		var b := Button.new()
		b.text = str(t.get("name", tid)).to_upper().replace("TRAPS & MINES", "MINES").replace("MISSILES & NUKES", "MISSILES").replace("AIR FORCE", "AIR")
		b.toggle_mode = true
		b.button_group = _tab_group
		b.position = Vector2(tx, 84)
		b.size = Vector2(80, 30)
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 11)
		b.pressed.connect(_on_tab.bind(tid))
		add_child(b)
		_tab_btns[tid] = b
		tx += 82.0
	_tab_btns[_tab].set_pressed_no_signal(true)
	_army_opt = OptionButton.new()
	_army_opt.position = Vector2(x0, 120)
	_army_opt.size = Vector2(210, 30)
	_army_opt.focus_mode = Control.FOCUS_NONE
	_army_opt.add_theme_font_size_override("font_size", 12)
	_army_opt.add_item("Show: every army")
	_army_ids = ["_shared"]
	_army_opt.add_item("Show: shared generic units")
	for fid2 in GameData.factions:
		if GameData.is_custom_faction(str(fid2)):
			continue
		_army_ids.append(str(fid2))
		_army_opt.add_item("Show: " + str(GameData.factions[fid2].get("name", fid2)))
	_army_opt.item_selected.connect(func(_i: int): _rebuild_tree())
	add_child(_army_opt)
	_search = LineEdit.new()
	_search.position = Vector2(x0 + 218, 120)
	_search.size = Vector2(180, 30)
	_search.placeholder_text = "search by name"
	_search.add_theme_font_size_override("font_size", 12)
	_search.text_changed.connect(func(_t: String): _rebuild_tree())
	add_child(_search)
	_count_label = _plain("", Vector2(x0 + 406, 124), Vector2(160, 24), 11, MilTheme.DIM)
	_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_tree = Tree.new()
	_tree.position = Vector2(x0, 156)
	_tree.size = Vector2(566, 428)
	_tree.columns = 3
	_tree.column_titles_visible = true
	_tree.hide_root = true
	_tree.select_mode = Tree.SELECT_ROW
	_tree.set_column_title(0, "UNIT / ITEM  (tick = this nation can build it)")
	_tree.set_column_title(1, "ARMY")
	_tree.set_column_title(2, "COST")
	_tree.set_column_expand(0, true)
	_tree.set_column_expand(1, false)
	_tree.set_column_expand(2, false)
	_tree.set_column_custom_minimum_width(1, 104)
	_tree.set_column_custom_minimum_width(2, 64)
	_tree.item_edited.connect(_on_item_edited)
	_tree.item_selected.connect(_on_item_selected)
	_tree.item_activated.connect(_on_item_activated)
	add_child(_tree)
	_btn("TICK ALL SHOWN", Vector2(x0, 592), Vector2(150, 30), func(): _check_shown(true))
	_btn("CLEAR ALL SHOWN", Vector2(x0 + 156, 592), Vector2(150, 30), func(): _check_shown(false))

	# --- right: the nation itself
	var rx := 880.0
	_lbl("NATION", Vector2(rx, 84), Vector2(200, 18), 12, GOLD)
	_name_edit = _line(Vector2(rx, 104), Vector2(376, 30), _on_name)
	_name_edit.placeholder_text = "Nation name"
	_tag_edit = _line(Vector2(rx, 138), Vector2(376, 28), _on_tagline, 80)
	_tag_edit.placeholder_text = "Motto / tagline"
	_desc_edit = _line(Vector2(rx, 170), Vector2(376, 28), _on_desc, 160)
	_desc_edit.placeholder_text = "Short description"
	_short_edit = _line(Vector2(rx, 202), Vector2(64, 28), _on_short, 4)
	_short_edit.placeholder_text = "TAG"
	var style_names: Array = []
	for s in STYLES:
		style_names.append(s[1])
	_style_opt = _opt(Vector2(rx + 72, 202), Vector2(304, 28), style_names, _on_style)
	_plain("Income", Vector2(rx, 238), Vector2(60, 20), 12)
	_income = _slider(Vector2(rx + 62, 242), Vector2(220, 18), _on_income)
	_income_lbl = _plain("x1.00", Vector2(rx + 290, 238), Vector2(86, 20), 12, MilTheme.TEXT)
	_plain("Start cash", Vector2(rx, 262), Vector2(60, 20), 12)
	_money = _slider(Vector2(rx + 62, 266), Vector2(220, 18), _on_money)
	_money_lbl = _plain("x1.00", Vector2(rx + 290, 262), Vector2(86, 20), 12, MilTheme.TEXT)

	_lbl("FLAG", Vector2(rx, 292), Vector2(80, 16), 11, GOLD)
	_flag_prev = FlagRect.new(Vector2(96, 64))
	_flag_prev.position = Vector2(rx, 312)
	add_child(_flag_prev)
	var pat_names: Array = []
	for p in PATTERNS:
		pat_names.append(p[1])
	_pat_opt = _opt(Vector2(rx + 108, 310), Vector2(268, 28), pat_names, _on_pattern)
	var emb_names: Array = []
	for e in EMBLEMS:
		emb_names.append(e[1])
	_emb_opt = _opt(Vector2(rx + 108, 344), Vector2(130, 28), emb_names, _on_emblem)
	_color_btn("c1", Vector2(rx + 246, 346))
	_color_btn("c2", Vector2(rx + 286, 346))
	_color_btn("c3", Vector2(rx + 326, 346))
	_color_btn("ec", Vector2(rx + 108, 378))
	_plain("colours 1 / 2 / 3 and emblem colour", Vector2(rx + 150, 382), Vector2(226, 18), 10, MilTheme.DIM)

	_lbl("SELECTED ITEM  (this nation only)", Vector2(rx, 408), Vector2(300, 16), 11, GOLD)
	_sel_title = _plain("Click a row on the left to edit it", Vector2(rx, 426), Vector2(376, 20), 13, MilTheme.TEXT)
	_f_name = _line(Vector2(rx, 448), Vector2(376, 28), _on_item_name)
	_f_name.placeholder_text = "Own name for this item"
	var fy := 482.0
	var col := 0
	for f in FIELDS:
		var fx := rx + float(col) * 190.0
		_plain(str(f[1]), Vector2(fx, fy), Vector2(60, 20), 11)
		var sp := SpinBox.new()
		sp.position = Vector2(fx + 58, fy - 3)
		sp.size = Vector2(124, 26)
		sp.min_value = float(f[2])
		sp.max_value = float(f[3])
		sp.step = float(f[4])
		sp.focus_mode = Control.FOCUS_CLICK
		sp.value_changed.connect(_on_spin.bind(str(f[0])))
		add_child(sp)
		_spins[str(f[0])] = sp
		col += 1
		if col == 2:
			col = 0
			fy += 30.0
	_plain("Start with", Vector2(rx, fy), Vector2(60, 20), 11)
	_start_spin = SpinBox.new()
	_start_spin.position = Vector2(rx + 58, fy - 3)
	_start_spin.size = Vector2(124, 26)
	_start_spin.min_value = 0.0
	_start_spin.max_value = 10.0
	_start_spin.step = 1.0
	_start_spin.value_changed.connect(_on_start)
	add_child(_start_spin)
	_plain("free at the start of a battle", Vector2(rx + 190, fy), Vector2(190, 20), 10, MilTheme.DIM)
	_info = RichTextLabel.new()
	_info.bbcode_enabled = true
	_info.position = Vector2(rx, fy + 26)
	_info.size = Vector2(376, 70)
	_info.add_theme_font_size_override("normal_font_size", 11)
	_info.add_theme_font_size_override("bold_font_size", 11)
	add_child(_info)

	# --- bottom bar
	_btn("UNIT CREATOR", Vector2(160, 660), Vector2(130, 40), _on_unit_creator)
	_btn("<  BACK", Vector2(28, 660), Vector2(120, 40), _on_back)
	_status = _plain("", Vector2(300, 668), Vector2(560, 24), 12, MilTheme.WARN)
	_btn("SAVE", Vector2(880, 654), Vector2(120, 46), func(): _save())
	var play := _btn("SAVE  +  BRIEFING  >>", Vector2(1008, 654), Vector2(248, 46), _on_play)
	play.add_theme_font_size_override("font_size", 14)
	play.add_theme_stylebox_override("normal", MilTheme.box(MilTheme.AMBER, MilTheme.AMBER, 1, 10, 6))
	play.add_theme_stylebox_override("hover", MilTheme.box(MilTheme.AMBER.lightened(0.15), Color.WHITE, 1, 10, 6))
	play.add_theme_color_override("font_color", MilTheme.BG_SOLID)
	play.add_theme_color_override("font_hover_color", MilTheme.BG_SOLID)


func _draw() -> void:
	draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(1280, 0), Vector2(1280, 720), Vector2(0, 720)]),
		PackedColorArray([Color(0.055, 0.065, 0.068), Color(0.055, 0.065, 0.068), Color(0.018, 0.022, 0.024), Color(0.018, 0.022, 0.024)]))
	for x in range(0, 1281, 80):
		draw_line(Vector2(x, 0), Vector2(x, 720), Color(0.7, 0.8, 0.7, 0.035), 1.0)
	for y in range(0, 721, 80):
		draw_line(Vector2(0, y), Vector2(1280, y), Color(0.7, 0.8, 0.7, 0.035), 1.0)
	for r in [Rect2(18, 78, 268, 548), Rect2(288, 78, 582, 548), Rect2(870, 78, 396, 568)]:
		draw_style_box(MilTheme.glass(MilTheme.BG, MilTheme.LINE, 14), r)


# ------------------------------------------------------------------ saved nations

func _refresh_nation_list() -> void:
	_nation_ids = GameData.nation_ids()
	_list.clear()
	for nid in _nation_ids:
		var n := GameData.read_nation(str(nid))
		_list.add_item(str(n.get("name", nid)))
	if _nid != "":
		var i := _nation_ids.find(_nid)
		if i >= 0:
			_list.select(i)


func _on_list_selected(i: int) -> void:
	if i >= 0 and i < _nation_ids.size():
		_load_nation(str(_nation_ids[i]))


func _fill_defaults() -> void:
	var def := GameData.new_nation("")
	for k in def:
		if not _n.has(k):
			_n[k] = def[k]
	for k2 in ["units", "structures", "strategic", "start"]:
		if typeof(_n[k2]) != TYPE_ARRAY:
			_n[k2] = []
	if typeof(_n["overrides"]) != TYPE_DICTIONARY:
		_n["overrides"] = {}
	if typeof(_n["flag"]) != TYPE_DICTIONARY:
		_n["flag"] = def["flag"]


func _load_nation(nid: String) -> void:
	_n = GameData.read_nation(nid)
	if _n.is_empty():
		return
	_nid = nid
	_fill_defaults()
	_sel_kind = ""
	_sel_id = ""
	_sync_widgets()
	_rebuild_tree()
	_say("")


func _on_new() -> void:
	var t: String = str(_template_ids[_template_opt.selected])
	if t == "_blank":
		_n = GameData.new_nation("")
		_n["units"] = []
		_n["structures"] = []
		_n["strategic"] = []
	else:
		_n = GameData.new_nation(t)
		if t != "":
			_n["name"] = "New " + str(GameData.factions[t].get("name", t))
	_nid = ""
	_sel_kind = ""
	_sel_id = ""
	_list.deselect_all()
	_sync_widgets()
	_rebuild_tree()
	_say("New nation - tick what it can build, then SAVE.", MilTheme.GOOD)


func _on_duplicate() -> void:
	_nid = ""
	_n["name"] = str(_n.get("name", "Nation")) + " 2"
	_list.deselect_all()
	_sync_widgets()
	_say("Copy made - press SAVE to keep it.", MilTheme.GOOD)


func _on_delete() -> void:
	if _nid == "":
		_say("This nation is not saved yet - nothing to delete.")
		return
	if not _del_armed:
		_del_armed = true
		_del_btn.text = "CLICK AGAIN TO DELETE"
		get_tree().create_timer(3.0).timeout.connect(func():
			if is_instance_valid(self):
				_disarm_delete())
		return
	GameData.delete_nation(_nid)
	_nid = ""
	_disarm_delete()
	_refresh_nation_list()
	_n = GameData.new_nation("")
	_sync_widgets()
	_rebuild_tree()
	_say("Nation deleted.", MilTheme.GOOD)


func _disarm_delete() -> void:
	_del_armed = false
	if _del_btn != null:
		_del_btn.text = "DELETE THIS NATION"


# ------------------------------------------------------------------ nation fields

func _sync_widgets() -> void:
	_loading = true
	_name_edit.text = str(_n.get("name", ""))
	_tag_edit.text = str(_n.get("tagline", ""))
	_desc_edit.text = str(_n.get("desc", ""))
	_short_edit.text = str(_n.get("short", ""))
	var si := 0
	for i in STYLES.size():
		if STYLES[i][0] == str(_n.get("style", "balanced")):
			si = i
	_style_opt.select(si)
	_income.value = float(_n.get("income", 1.0))
	_money.value = float(_n.get("money", 1.0))
	_income_lbl.text = "x%.2f" % _income.value
	_money_lbl.text = "x%.2f" % _money.value
	var fd: Dictionary = _n.get("flag", {})
	var pi := 0
	for i2 in PATTERNS.size():
		if PATTERNS[i2][0] == str(fd.get("pattern", "hbands")):
			pi = i2
	_pat_opt.select(pi)
	var ei := 0
	for i3 in EMBLEMS.size():
		if EMBLEMS[i3][0] == str(fd.get("emblem", "star")):
			ei = i3
	_emb_opt.select(ei)
	var defaults := {"c1": "#2a4a8a", "c2": "#f2f2ee", "c3": "#b8202a", "ec": "#f5c518"}
	for key in _col_btns:
		var cb: ColorPickerButton = _col_btns[key]
		cb.color = Color.from_string(str(fd.get(key, defaults[key])), Color.WHITE)
	_sel_title.text = "Click a row on the left to edit it"
	_f_name.text = ""
	_f_name.editable = false
	for k in _spins:
		var sp: SpinBox = _spins[k]
		sp.editable = false
		sp.set_value_no_signal(0.0)
	_start_spin.editable = false
	_start_spin.set_value_no_signal(0.0)
	_info.text = ""
	_loading = false
	_update_preview()
	_update_counts()


func _on_name(t: String) -> void:
	if not _loading:
		_n["name"] = t


func _on_tagline(t: String) -> void:
	if not _loading:
		_n["tagline"] = t


func _on_desc(t: String) -> void:
	if not _loading:
		_n["desc"] = t


func _on_short(t: String) -> void:
	if not _loading:
		_n["short"] = t.to_upper()


func _on_style(i: int) -> void:
	if not _loading:
		_n["style"] = STYLES[i][0]


func _on_income(v: float) -> void:
	_income_lbl.text = "x%.2f" % v
	if not _loading:
		_n["income"] = snappedf(v, 0.05)


func _on_money(v: float) -> void:
	_money_lbl.text = "x%.2f" % v
	if not _loading:
		_n["money"] = snappedf(v, 0.05)


func _on_pattern(i: int) -> void:
	if not _loading:
		var fd: Dictionary = _n["flag"]
		fd["pattern"] = PATTERNS[i][0]
		_update_preview()


func _on_emblem(i: int) -> void:
	if not _loading:
		var fd: Dictionary = _n["flag"]
		fd["emblem"] = EMBLEMS[i][0]
		_update_preview()


func _on_color(c: Color, key: String) -> void:
	if not _loading:
		var fd: Dictionary = _n["flag"]
		fd[key] = "#" + c.to_html(false)
		_update_preview()


func _update_preview() -> void:
	GameData.factions[PREVIEW_ID] = GameData.nation_to_faction("_preview", _n)
	_flag_prev.set_faction(PREVIEW_ID)
	_flag_prev.queue_redraw()


# ------------------------------------------------------------------ the item picker

func _on_tab(tid: String) -> void:
	_tab = tid
	_rebuild_tree()


func _key_for(kind: String) -> String:
	match kind:
		"unit": return "units"
		"structure": return "structures"
	return "strategic"


func _is_allowed(kind: String, id: String) -> bool:
	var arr: Array = _n[_key_for(kind)]
	return arr.has(id)


func _set_allowed(kind: String, id: String, on: bool) -> void:
	var arr: Array = _n[_key_for(kind)]
	if on and not arr.has(id):
		arr.append(id)
	elif not on:
		arr.erase(id)
	_update_counts()


func _update_counts() -> void:
	var u: Array = _n.get("units", [])
	var s: Array = _n.get("structures", [])
	var m: Array = _n.get("strategic", [])
	_count_label.text = "%d units  %d defenses  %d missiles" % [u.size(), s.size(), m.size()]


func _rebuild_tree() -> void:
	_tree.clear()
	var root := _tree.create_item()
	var flt := ""
	if _army_opt.selected > 0:
		flt = str(_army_ids[_army_opt.selected - 1])
	var q := _search.text.strip_edges().to_lower()
	for pair in GameData.items_for_tab(_tab):
		var kind: String = pair[0]
		var id: String = pair[1]
		if kind == "national":
			continue
		var d: Dictionary = GameData.get_def(kind, id)
		var owner := str(d.get("exclusive", ""))
		if kind == "unit" and flt != "":
			if flt == "_shared":
				if owner != "":
					continue
			else:
				if owner != "" and owner != flt:
					continue
				if owner == "" and GameData.is_replaced(flt, id):
					continue
		var nm := str(d.get("name", id))
		if q != "" and nm.to_lower().find(q) < 0 and id.find(q) < 0:
			continue
		var it := _tree.create_item(root)
		it.set_cell_mode(0, TreeItem.CELL_MODE_CHECK)
		it.set_text(0, nm)
		it.set_editable(0, true)
		it.set_checked(0, _is_allowed(kind, id))
		it.set_metadata(0, [kind, id])
		var tex: Texture2D = SpriteLib.get_texture(str(d.get("sprite", id)), str(d.get("shape", "box")))
		if tex != null:
			it.set_icon(0, tex)
			it.set_icon_max_width(0, 34)
		var army := "Custom" if bool(d.get("custom", false)) else "Generic"
		if owner != "" and GameData.factions.has(owner):
			army = str(GameData.factions[owner].get("name", owner))
		elif kind != "unit":
			army = "Shared"
		it.set_text(1, army)
		it.set_text(2, "$%d" % int(float(d.get("cost", 0))))
		it.set_custom_color(1, MilTheme.DIM)
		it.set_custom_color(2, MilTheme.GOLD)
	_update_counts()


func _on_item_edited() -> void:
	var it: TreeItem = _tree.get_edited()
	if it == null:
		return
	var meta: Array = it.get_metadata(0)
	_set_allowed(str(meta[0]), str(meta[1]), it.is_checked(0))


func _on_item_activated() -> void:
	var it: TreeItem = _tree.get_selected()
	if it == null:
		return
	var meta: Array = it.get_metadata(0)
	var on := not it.is_checked(0)
	it.set_checked(0, on)
	_set_allowed(str(meta[0]), str(meta[1]), on)


func _check_shown(on: bool) -> void:
	var it: TreeItem = _tree.get_root().get_first_child()
	while it != null:
		var meta: Array = it.get_metadata(0)
		it.set_checked(0, on)
		_set_allowed(str(meta[0]), str(meta[1]), on)
		it = it.get_next()


# ------------------------------------------------------------------ the selected item

func _on_item_selected() -> void:
	var it: TreeItem = _tree.get_selected()
	if it == null:
		return
	var meta: Array = it.get_metadata(0)
	_select_row(str(meta[0]), str(meta[1]))


func _overrides_for(id: String) -> Dictionary:
	var all: Dictionary = _n["overrides"]
	var ov: Dictionary = all.get(id, {})
	return ov


func _select_row(kind: String, id: String) -> void:
	_sel_kind = kind
	_sel_id = id
	var d: Dictionary = GameData.get_def(kind, id)
	var ov := _overrides_for(id)
	_loading = true
	_sel_title.text = str(d.get("name", id))
	_f_name.editable = true
	_f_name.text = str(ov.get("name", ""))
	_f_name.placeholder_text = str(d.get("name", id))
	for f in FIELDS:
		var key := str(f[0])
		var sp: SpinBox = _spins[key]
		var has_field := d.has(key) and float(d.get(key, 0.0)) > 0.0
		sp.editable = has_field
		sp.set_value_no_signal(float(ov.get(key, d.get(key, 0.0))))
	_start_spin.editable = kind == "unit"
	var cnt := 0
	for e in _n["start"]:
		if str(e[0]) == id:
			cnt = int(e[1])
	_start_spin.set_value_no_signal(float(cnt))
	_info.text = _info_text(d)
	_loading = false


func _info_text(d: Dictionary) -> String:
	var t := ""
	var cls := str(d.get("class", ""))
	if cls != "":
		t += "[b]%s[/b]  " % cls
	var tab := str(d.get("tab", ""))
	t += "[color=#9aa090]%s[/color]\n" % tab
	var desc := str(d.get("desc", ""))
	if desc != "":
		t += desc.substr(0, 150) + ("..." if desc.length() > 150 else "") + "\n"
	var specs := str(d.get("specs", ""))
	if specs != "":
		t += "[color=#9aa090]%s[/color]" % specs
	return t


func _on_item_name(t: String) -> void:
	if _loading or _sel_id == "":
		return
	var base: Dictionary = GameData.get_def(_sel_kind, _sel_id)
	var all: Dictionary = _n["overrides"]
	var ov: Dictionary = all.get(_sel_id, {})
	if t.strip_edges() == "" or t == str(base.get("name", "")):
		ov.erase("name")
	else:
		ov["name"] = t
	_store_override(_sel_id, ov)


func _on_spin(v: float, key: String) -> void:
	if _loading or _sel_id == "":
		return
	var base: Dictionary = GameData.get_def(_sel_kind, _sel_id)
	var all: Dictionary = _n["overrides"]
	var ov: Dictionary = all.get(_sel_id, {})
	if absf(v - float(base.get(key, 0.0))) < 0.05:
		ov.erase(key)
	else:
		ov[key] = v
	_store_override(_sel_id, ov)


func _store_override(id: String, ov: Dictionary) -> void:
	var all: Dictionary = _n["overrides"]
	if ov.is_empty():
		all.erase(id)
	else:
		all[id] = ov
	_update_preview()


func _on_start(v: float) -> void:
	if _loading or _sel_id == "" or _sel_kind != "unit":
		return
	var start: Array = _n["start"]
	for i in range(start.size() - 1, -1, -1):
		if str(start[i][0]) == _sel_id:
			start.remove_at(i)
	if v > 0.0:
		if start.size() >= 9:
			_say("At most 9 different starting units.")
			_start_spin.set_value_no_signal(0.0)
			return
		start.append([_sel_id, int(v)])
		_set_allowed("unit", _sel_id, true)
		var it: TreeItem = _tree.get_selected()
		if it != null:
			it.set_checked(0, true)
	_update_preview()


# ------------------------------------------------------------------ save / leave

func _say(t: String, col: Color = MilTheme.WARN) -> void:
	if _status != null:
		_status.text = t
		_status.add_theme_color_override("font_color", col)


func _slug(s: String) -> String:
	var out := ""
	for ch in s.to_lower():
		var c: String = ch
		if (c >= "a" and c <= "z") or (c >= "0" and c <= "9"):
			out += c
		elif not out.ends_with("_"):
			out += "_"
	out = out.strip_edges().trim_prefix("_").trim_suffix("_")
	return out if out != "" else "nation"


func _unique_id(nm: String) -> String:
	var base := _slug(nm)
	var taken: Array = GameData.nation_ids()
	var id := base
	var k := 2
	while taken.has(id):
		id = "%s_%d" % [base, k]
		k += 1
	return id


func _save() -> bool:
	var nm := str(_n.get("name", "")).strip_edges()
	if nm == "":
		_say("Give your nation a name first.")
		return false
	var units: Array = _n["units"]
	if units.is_empty():
		_say("Tick at least one unit (Infantry / Vehicles / Air / Navy tabs).")
		return false
	if _nid == "":
		_nid = _unique_id(nm)
	# starting forces must be units the nation may build
	var start: Array = _n["start"]
	for i in range(start.size() - 1, -1, -1):
		if not units.has(str(start[i][0])):
			start.remove_at(i)
	if _n.get("short", "") == "":
		_n["short"] = nm.substr(0, 3).to_upper()
	if not GameData.save_nation(_nid, _n):
		_say("Could not write user://nations/ (is the folder writable?)", MilTheme.BAD)
		return false
	_refresh_nation_list()
	_say("Saved '%s'.  It is now in the briefing screen." % nm, MilTheme.GOOD)
	return true


func _on_play() -> void:
	if not _save():
		return
	SaveManager.pending_p_faction = GameData.NATION_PREFIX + _nid
	SaveManager.pending_p_strategy = "custom"
	get_tree().change_scene_to_file("res://scenes/prematch.tscn")


func _on_unit_creator() -> void:
	UnitCreator.return_scene = "res://scenes/nation_builder.tscn"
	NationBuilder.open_id = _nid
	get_tree().change_scene_to_file("res://scenes/unit_creator.tscn")


func _on_back() -> void:
	get_tree().change_scene_to_file(return_scene)


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		_on_back()
		get_viewport().set_input_as_handled()
