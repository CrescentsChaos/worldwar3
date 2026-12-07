class_name MapEditor
extends Control
## In-game tile map editor (main menu > MAP EDITOR). One pixel of the overview = one 16 x 16 px tile.
##
##   left mouse   paint with the selected tile      right / middle mouse drag or WASD   pan      wheel   zoom
##   B brush  R rectangle  F flood fill  I pick      M mirror (point symmetry, fair for both armies)
##   G grid  P real-terrain preview  Ctrl+Z / Ctrl+Y undo / redo
## SAVE writes user://data/maps/<id>.json (a map with that id replaces the bundled one, a new id adds a new map).
## EXPORT PNG / IMPORT PNG exchange the map with an image editor: user://maps/<id>.png, 1 pixel = 1 tile.

const PANEL_W := 236.0
const TOOL_NAMES := ["Grass", "Dirt", "Forest (blocks vehicles)", "Rocks (block everything)", "Shallows (ford)", "River", "Deep water", "Road / bridge", "Erase road / bridge"]

var map_id := ""
var mdef: Dictionary = {}
var img: Image
var tex: ImageTexture
var view: Control
var world: Node2D = null
var preview := false
var zoom := 0.16
var off := Vector2.ZERO
var tool_id := 0
var shape := "brush"
var brush := 1
var mirror := false
var show_grid := true
var show_sites := true
var _stroke: Dictionary = {}
var _undo: Array = []
var _redo: Array = []
var _painting := false
var _panning := false
var _dirty := false
var _rect_start := Vector2i(-1, -1)
var _last_cell := Vector2i(-1, -1)
var _hover := Vector2i(-1, -1)
var _status: Label
var _map_pick: OptionButton
var _id_edit: LineEdit
var _tool_buttons: Array = []
var _shape_buttons: Dictionary = {}


func _ready() -> void:
	theme = MilTheme.theme()
	Engine.time_scale = 1.0
	get_tree().paused = false
	_build_ui()
	var ids: Array = GameData.map_ids()
	if ids.is_empty():
		_say("No maps found in data/maps")
		return
	_load_map(str(ids[0]))


# ------------------------------------------------------------------ UI

func _btn(text: String, cb: Callable, toggle: bool = false) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 26)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 11)
	MilTheme.style_menu(b)
	b.toggle_mode = toggle
	b.pressed.connect(cb)
	return b


func _head(text: String) -> Label:
	var l := MilTheme.caption(text, Vector2.ZERO, Vector2.ZERO, MilTheme.AMBER_DIM, 11)
	l.custom_minimum_size = Vector2(0, 20)
	return l


func _build_ui() -> void:
	view = Control.new()
	view.position = Vector2(PANEL_W, 0.0)
	view.size = Vector2(1280.0 - PANEL_W, 720.0)
	view.clip_contents = true
	view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	view.draw.connect(_draw_view)
	view.gui_input.connect(_view_input)
	add_child(view)
	var panel := ColorRect.new()
	panel.color = Color(0.05, 0.06, 0.055)
	panel.position = Vector2.ZERO
	panel.size = Vector2(PANEL_W, 720.0)
	panel.z_index = 200
	add_child(panel)
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(6, 6)
	scroll.size = Vector2(PANEL_W - 12.0, 708.0)
	panel.add_child(scroll)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(PANEL_W - 24.0, 0)
	box.add_theme_constant_override("separation", 3)
	scroll.add_child(box)
	box.add_child(_head("MAP EDITOR"))
	_map_pick = OptionButton.new()
	for mid in GameData.map_ids():
		_map_pick.add_item(str(mid))
	_map_pick.item_selected.connect(func(i: int): _load_map(_map_pick.get_item_text(i)))
	box.add_child(_map_pick)
	box.add_child(_head("TILES"))
	var tg := ButtonGroup.new()
	for i in TOOL_NAMES.size():
		var row := HBoxContainer.new()
		var sw := ColorRect.new()
		sw.custom_minimum_size = Vector2(22, 22)
		if i < 7:
			sw.color = MapGrid.T_COLORS[i]
		elif i == 7:
			sw.color = Color(0.58, 0.52, 0.40)
		else:
			sw.color = Color(0.15, 0.15, 0.15)
		row.add_child(sw)
		var ti := i
		var b := _btn(str(TOOL_NAMES[i]), _set_tool.bind(ti), true)
		b.button_group = tg
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
		box.add_child(row)
		_tool_buttons.append(b)
	(_tool_buttons[0] as Button).button_pressed = true
	box.add_child(_head("TOOL"))
	var sg := ButtonGroup.new()
	var srow := GridContainer.new()
	srow.columns = 2
	for sn in ["brush", "rect", "fill", "pick"]:
		var sname: String = sn
		var sb := _btn("%s  (%s)" % [sname.to_upper(), sname.substr(0, 1).to_upper()], _set_shape.bind(sname), true)
		sb.button_group = sg
		sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		srow.add_child(sb)
		_shape_buttons[sname] = sb
	box.add_child(srow)
	(_shape_buttons["brush"] as Button).button_pressed = true
	box.add_child(_head("BRUSH SIZE"))
	var bg := ButtonGroup.new()
	var brow := HBoxContainer.new()
	for n in [1, 3, 5, 9]:
		var bn: int = n
		var bb := _btn(str(bn), _set_brush.bind(bn), true)
		bb.button_group = bg
		bb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		brow.add_child(bb)
		if bn == 1:
			bb.button_pressed = true
	box.add_child(brow)
	var mb := _btn("MIRROR  (M)", _toggle_mirror, true)
	box.add_child(mb)
	var gb := _btn("GRID  (G)", _toggle_grid, true)
	gb.button_pressed = true
	box.add_child(gb)
	var sib := _btn("BUILDINGS / ZONES", _toggle_sites, true)
	sib.button_pressed = true
	box.add_child(sib)
	var urow := HBoxContainer.new()
	var ub := _btn("UNDO", _do_undo)
	ub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var rb := _btn("REDO", _do_redo)
	rb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	urow.add_child(ub)
	urow.add_child(rb)
	box.add_child(urow)
	box.add_child(_btn("PREVIEW REAL TERRAIN  (P)", _toggle_preview))
	box.add_child(_head("SAVE AS (map id)"))
	_id_edit = LineEdit.new()
	_id_edit.add_theme_font_size_override("font_size", 12)
	box.add_child(_id_edit)
	box.add_child(_btn("SAVE MAP", _save))
	box.add_child(_btn("EXPORT PNG", _export_png))
	box.add_child(_btn("IMPORT PNG", _import_png))
	box.add_child(_btn("OPEN MAP FOLDER", _open_folder))
	box.add_child(_btn("BACK TO MENU", _back))
	_status = MilTheme.caption("", Vector2(PANEL_W + 8.0, 700.0), Vector2(1000, 18), Color(0.75, 0.8, 0.72), 12)
	_status.z_index = 200
	add_child(_status)


func _say(t: String) -> void:
	if _status != null:
		_status.text = t


func _set_brush(n: int) -> void:
	brush = n


func _toggle_mirror() -> void:
	mirror = not mirror


func _toggle_grid() -> void:
	show_grid = not show_grid
	view.queue_redraw()


func _toggle_sites() -> void:
	show_sites = not show_sites
	view.queue_redraw()


func _do_undo() -> void:
	_undo_step(_undo, _redo)


func _do_redo() -> void:
	_undo_step(_redo, _undo)


func _back() -> void:
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")


func _set_tool(i: int) -> void:
	tool_id = i


func _set_shape(s: String) -> void:
	shape = s


# ------------------------------------------------------------------ map loading

func _load_map(id: String) -> void:
	map_id = id
	_say("Loading %s ..." % id)
	GameData.set_map(id)
	mdef = GameData.map_def().duplicate(true)
	Water.configure(mdef)
	RoadNet.configure(mdef)
	MapGrid.configure(mdef)
	TileLib.set_map(id, mdef.get("biome", {}))
	if not MapGrid.custom:
		# older maps: let the terrain builder place its procedural forests into the grid first
		var tmp := TerrainLayer.new()
		add_child(tmp)
		tmp.setup_terrain(mdef)
		tmp.queue_free()
		MapGrid.custom = true
		MapGrid.commit()
	_undo.clear()
	_redo.clear()
	_id_edit.text = id
	for i in _map_pick.item_count:
		if _map_pick.get_item_text(i) == id:
			_map_pick.select(i)
	_rebuild_image()
	_fit()
	_say("%s loaded. Paint with the left mouse button." % id)


func _fit() -> void:
	zoom = (1280.0 - PANEL_W) / float(Water.W)
	var h := float(Water.ROWS * Water.CELL) * zoom
	off = Vector2(0.0, (720.0 - h) * 0.5 - float(Water.Y_MIN) * zoom)
	_apply_world_xf()
	view.queue_redraw()


func _rebuild_image() -> void:
	img = Image.create(MapGrid.COLS, MapGrid.ROWS, false, Image.FORMAT_RGBA8)
	for i in MapGrid.COLS * MapGrid.ROWS:
		img.set_pixel(i % MapGrid.COLS, i / MapGrid.COLS, MapGrid.tile_color(i))
	tex = ImageTexture.create_from_image(img)
	view.queue_redraw()


func _px(i: int) -> void:
	img.set_pixel(i % MapGrid.COLS, i / MapGrid.COLS, MapGrid.tile_color(i))
	_dirty = true


func _apply_world_xf() -> void:
	if world != null:
		world.position = Vector2(PANEL_W, 0.0) + off
		world.scale = Vector2(zoom, zoom)


# ------------------------------------------------------------------ drawing

func _draw_view() -> void:
	view.draw_rect(Rect2(Vector2.ZERO, view.size), Color(0.03, 0.04, 0.04))
	if preview or tex == null:
		return
	var origin := off + Vector2(0.0, float(Water.Y_MIN)) * zoom
	view.draw_texture_rect(tex, Rect2(origin, Vector2(float(Water.W), float(Water.ROWS * Water.CELL)) * zoom), false)
	var cp := float(MapGrid.CELL) * zoom
	if show_grid and cp >= 7.0:
		var x0 := maxi(0, int(floorf(-origin.x / cp)))
		var x1 := mini(MapGrid.COLS, int(ceilf((view.size.x - origin.x) / cp)))
		var y0 := maxi(0, int(floorf(-origin.y / cp)))
		var y1 := mini(MapGrid.ROWS, int(ceilf((view.size.y - origin.y) / cp)))
		for x in range(x0, x1 + 1):
			view.draw_line(origin + Vector2(float(x) * cp, float(y0) * cp), origin + Vector2(float(x) * cp, float(y1) * cp), Color(0, 0, 0, 0.25), 1.0)
		for y in range(y0, y1 + 1):
			view.draw_line(origin + Vector2(float(x0) * cp, float(y) * cp), origin + Vector2(float(x1) * cp, float(y) * cp), Color(0, 0, 0, 0.25), 1.0)
	if show_sites:
		var ft := Battle.FIELD_TOP
		var fb := Battle.FIELD_BOTTOM
		view.draw_rect(Rect2(off + Vector2(0.0, ft) * zoom, Vector2(float(Battle.W), fb - ft) * zoom), Color(1, 1, 0.6, 0.5), false, 1.0)
		var mid_y := (ft + fb) * 0.5
		for hq in [Vector2(Battle.BASE_MARGIN, mid_y), Vector2(float(Battle.W) - Battle.BASE_MARGIN, mid_y)]:
			view.draw_circle(off + (hq as Vector2) * zoom, maxf(60.0 * zoom, 3.0), Color(1.0, 0.8, 0.2, 0.8))
		for e in GameData.country:
			var lx := float(e[1])
			var ly := float(e[2])
			for q in [Vector2(lx, ly), Vector2(float(Battle.W) - lx, ft + fb - ly)]:
				var sp: Vector2 = off + (q as Vector2) * zoom
				view.draw_rect(Rect2(sp - Vector2(3, 3), Vector2(6, 6)), Color(0.9, 0.3, 0.3, 0.9))
		for sc in mdef.get("sectors", []):
			var sd: Dictionary = sc
			var spos: Vector2 = off + Vector2(float(sd.get("x", 0)), float(sd.get("y", 0))) * zoom
			view.draw_arc(spos, float(sd.get("r", 150)) * zoom, 0.0, TAU, 32, Color(0.4, 0.9, 1.0, 0.8), 1.5)
	if _hover.x >= 0:
		var n := brush
		var hp := origin + Vector2(float(_hover.x - n / 2), float(_hover.y - n / 2)) * cp
		view.draw_rect(Rect2(hp, Vector2(float(n), float(n)) * cp), Color(1, 1, 1, 0.9), false, 1.5)
	if _painting and shape == "rect" and _rect_start.x >= 0 and _hover.x >= 0:
		var a := Vector2i(mini(_rect_start.x, _hover.x), mini(_rect_start.y, _hover.y))
		var b := Vector2i(maxi(_rect_start.x, _hover.x), maxi(_rect_start.y, _hover.y))
		view.draw_rect(Rect2(origin + Vector2(a) * cp, Vector2(b - a + Vector2i.ONE) * cp), Color(1, 1, 0.3, 0.9), false, 2.0)


func _process(delta: float) -> void:
	if _dirty and tex != null:
		_dirty = false
		tex.update(img)
		view.queue_redraw()
	if get_viewport().gui_get_focus_owner() is LineEdit:
		return
	var mv := Vector2.ZERO
	if Input.is_key_pressed(KEY_A):
		mv.x += 1.0
	if Input.is_key_pressed(KEY_D):
		mv.x -= 1.0
	if Input.is_key_pressed(KEY_W):
		mv.y += 1.0
	if Input.is_key_pressed(KEY_S):
		mv.y -= 1.0
	if mv != Vector2.ZERO:
		off += mv * 600.0 * delta
		_apply_world_xf()
		view.queue_redraw()


# ------------------------------------------------------------------ input

func _cell_at(pos: Vector2) -> Vector2i:
	var w := (pos - off) / zoom
	return Vector2i(int(floorf(w.x / float(MapGrid.CELL))), int(floorf((w.y - float(Water.Y_MIN)) / float(MapGrid.CELL))))


func _in_grid(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < MapGrid.COLS and c.y < MapGrid.ROWS


func _view_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if mb.pressed:
				var zn := clampf(zoom * (1.18 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.18), 0.08, 3.0)
				off = mb.position - (mb.position - off) * (zn / zoom)
				zoom = zn
				_apply_world_xf()
				view.queue_redraw()
		elif mb.button_index == MOUSE_BUTTON_RIGHT or mb.button_index == MOUSE_BUTTON_MIDDLE:
			_panning = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_LEFT and not preview:
			var c := _cell_at(mb.position)
			if mb.pressed:
				_begin(c)
			else:
				_end(c)
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		_hover = _cell_at(mm.position)
		if _panning:
			off += mm.relative
			_apply_world_xf()
		elif _painting and shape == "brush":
			_line_to(_hover)
		if _in_grid(_hover):
			var i := _hover.y * MapGrid.COLS + _hover.x
			_say("tile %d, %d   %s%s   zoom %.2f" % [_hover.x, _hover.y, str(MapGrid.T_NAMES[int(MapGrid.base[i])]),
				"  + road" if int(MapGrid.over[i]) == MapGrid.O_ROAD else ("  + bridge" if int(MapGrid.over[i]) == MapGrid.O_BRIDGE else ""), zoom])
		view.queue_redraw()


func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k == null or not k.pressed or k.echo:
		return
	if k.ctrl_pressed or k.meta_pressed:
		if k.keycode == KEY_Z:
			_undo_step(_undo, _redo)
		elif k.keycode == KEY_Y:
			_undo_step(_redo, _undo)
		return
	match k.keycode:
		KEY_B: _pick_shape("brush")
		KEY_R: _pick_shape("rect")
		KEY_F: _pick_shape("fill")
		KEY_I: _pick_shape("pick")
		KEY_M:
			mirror = not mirror
			_say("Mirror %s" % ("ON" if mirror else "off"))
		KEY_G:
			show_grid = not show_grid
			view.queue_redraw()
		KEY_P: _toggle_preview()


func _pick_shape(s: String) -> void:
	shape = s
	(_shape_buttons[s] as Button).set_pressed_no_signal(true)


# ------------------------------------------------------------------ painting

func _begin(c: Vector2i) -> void:
	if not _in_grid(c):
		return
	match shape:
		"pick":
			var i := c.y * MapGrid.COLS + c.x
			var t := MapGrid.TOOL_ROAD if int(MapGrid.over[i]) == MapGrid.O_ROAD else int(MapGrid.base[i])
			tool_id = t
			(_tool_buttons[t] as Button).set_pressed_no_signal(true)
			for b in _tool_buttons:
				if b != _tool_buttons[t]:
					(b as Button).set_pressed_no_signal(false)
		"fill":
			_stroke = {}
			_flood(c)
			_push_stroke()
		"rect":
			_painting = true
			_rect_start = c
		_:
			_painting = true
			_stroke = {}
			_last_cell = c
			_stamp(c)


func _end(c: Vector2i) -> void:
	if not _painting:
		return
	_painting = false
	if shape == "rect" and _rect_start.x >= 0:
		_stroke = {}
		var x0 := mini(_rect_start.x, c.x)
		var x1 := maxi(_rect_start.x, c.x)
		var y0 := mini(_rect_start.y, c.y)
		var y1 := maxi(_rect_start.y, c.y)
		for y in range(y0, y1 + 1):
			for x in range(x0, x1 + 1):
				_paint_cell(x, y)
		_rect_start = Vector2i(-1, -1)
	_push_stroke()


func _line_to(c: Vector2i) -> void:
	var a := Vector2(_last_cell)
	var b := Vector2(c)
	var n := maxi(1, int(a.distance_to(b)))
	for s in range(1, n + 1):
		_stamp(Vector2i(a.lerp(b, float(s) / float(n)).round()))
	_last_cell = c


func _stamp(c: Vector2i) -> void:
	var half := brush / 2
	for dy in range(-half, brush - half):
		for dx in range(-half, brush - half):
			_paint_cell(c.x + dx, c.y + dy)


func _paint_cell(cx: int, cy: int) -> void:
	_paint_one(cx, cy)
	if mirror:
		_paint_one(MapGrid.COLS - 1 - cx, MapGrid.ROWS - 1 - cy)


func _paint_one(cx: int, cy: int) -> void:
	if cx < 0 or cy < 0 or cx >= MapGrid.COLS or cy >= MapGrid.ROWS:
		return
	var i := cy * MapGrid.COLS + cx
	if not _stroke.has(i):
		_stroke[i] = [int(MapGrid.base[i]), int(MapGrid.over[i])]
	MapGrid.paint(cx, cy, tool_id)
	_px(i)


func _flood(c: Vector2i) -> void:
	var cols := MapGrid.COLS
	var i0 := c.y * cols + c.x
	var tb := int(MapGrid.base[i0])
	var to := int(MapGrid.over[i0])
	var seen := PackedByteArray()
	seen.resize(cols * MapGrid.ROWS)
	var stack: Array = [i0]
	while not stack.is_empty():
		var i: int = stack.pop_back()
		if int(seen[i]) == 1:
			continue
		seen[i] = 1
		if int(MapGrid.base[i]) != tb or int(MapGrid.over[i]) != to:
			continue
		var x := i % cols
		var y := i / cols
		_paint_one(x, y)
		if x > 0:
			stack.append(i - 1)
		if x < cols - 1:
			stack.append(i + 1)
		if y > 0:
			stack.append(i - cols)
		if y < MapGrid.ROWS - 1:
			stack.append(i + cols)


func _push_stroke() -> void:
	if _stroke.is_empty():
		return
	_undo.append(_stroke)
	if _undo.size() > 80:
		_undo.remove_at(0)
	_redo.clear()
	_stroke = {}


func _undo_step(from: Array, to: Array) -> void:
	if from.is_empty():
		return
	var s: Dictionary = from.pop_back()
	var inv: Dictionary = {}
	for k in s:
		var i: int = k
		var old: Array = s[k]
		inv[i] = [int(MapGrid.base[i]), int(MapGrid.over[i])]
		MapGrid.set_cell(i, int(old[0]), int(old[1]))
		_px(i)
	to.append(inv)


# ------------------------------------------------------------------ preview / files

func _toggle_preview() -> void:
	preview = not preview
	if preview:
		_say("Building the real terrain ...")
		MapGrid.commit()
		world = Node2D.new()
		world.z_index = 100
		add_child(world)
		var t := TerrainLayer.new()
		world.add_child(t)
		TileLib.set_map(map_id, mdef.get("biome", {}))
		t.setup_terrain(mdef)
		_apply_world_xf()
		_say("PREVIEW: this is what the battle looks like. Press P to go back to editing.")
	else:
		if world != null:
			world.queue_free()
			world = null
		_say("Editing")
	view.queue_redraw()


func _save() -> void:
	var id := _id_edit.text.strip_edges().to_lower().replace(" ", "_")
	if id == "" or not id.is_valid_filename():
		_say("Enter a valid map id (letters, digits, _) first")
		return
	MapGrid.commit()
	var out: Dictionary = mdef.duplicate(true)
	out["grid"] = MapGrid.to_dict()
	out["waterways"] = []
	out["bridges"] = []
	out["roads"] = []
	out["procedural"] = false
	if id != map_id:
		out["name"] = id.replace("_", " ").capitalize()
	DirAccess.make_dir_recursive_absolute("user://data/maps")
	var path := "user://data/maps/%s.json" % id
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		_say("Could not write " + path)
		return
	f.store_string(JSON.stringify(out))
	f.close()
	GameData.reload()
	_say("Saved " + ProjectSettings.globalize_path(path))
	if id != map_id:
		_map_pick.add_item(id)
		map_id = id
		_map_pick.select(_map_pick.item_count - 1)


func _export_png() -> void:
	DirAccess.make_dir_recursive_absolute("user://maps")
	var path := "user://maps/%s.png" % map_id
	img.save_png(path)
	_say("Exported " + ProjectSettings.globalize_path(path))


func _import_png() -> void:
	var path := "user://maps/%s.png" % map_id
	if not FileAccess.file_exists(path):
		_say("Put your PNG at " + ProjectSettings.globalize_path(path))
		return
	var im := Image.load_from_file(path)
	if im == null or im.get_width() != MapGrid.COLS or im.get_height() != MapGrid.ROWS:
		_say("The PNG must be exactly %d x %d pixels (1 pixel = 1 tile)" % [MapGrid.COLS, MapGrid.ROWS])
		return
	var pal := MapGrid.palette_entries()
	for y in MapGrid.ROWS:
		for x in MapGrid.COLS:
			var c := im.get_pixel(x, y)
			var best := 0
			var bd := 1.0e9
			for k in pal.size():
				var pc: Color = (pal[k] as Array)[0]
				var d := (pc.r - c.r) * (pc.r - c.r) + (pc.g - c.g) * (pc.g - c.g) + (pc.b - c.b) * (pc.b - c.b)
				if d < bd:
					bd = d
					best = k
			var e: Array = pal[best]
			var i := y * MapGrid.COLS + x
			if int(e[1]) >= 0:
				MapGrid.set_cell(i, int(e[1]), MapGrid.O_NONE)
			elif int(e[2]) == MapGrid.O_BRIDGE:
				MapGrid.set_cell(i, MapGrid.RIVER, MapGrid.O_BRIDGE)
			else:
				MapGrid.set_cell(i, MapGrid.GRASS, MapGrid.O_ROAD)
	MapGrid.commit()
	_undo.clear()
	_redo.clear()
	_rebuild_image()
	_say("Imported " + path)


func _open_folder() -> void:
	DirAccess.make_dir_recursive_absolute("user://data/maps")
	OS.shell_open(ProjectSettings.globalize_path("user://data/maps"))
