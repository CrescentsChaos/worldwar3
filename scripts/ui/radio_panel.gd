class_name RadioPanel
extends Control
## RADIO NET: the last few radio lines as subtitles, docked in the right column under the stance buttons so it never
## covers the feed, the unit card, the command panel or the minimap. Long lines wrap to two rows. The line being
## transmitted shows animated signal bars. Click a line (or press Space) to jump the camera to where the report came from.
## M mutes the voices.

const SHOW := 4
const LIFE := 16.0
const HEAD := 20.0
const ROW := 34.0
var battle


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(296, HEAD + float(SHOW) * ROW)


func _process(_d: float) -> void:
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		var lines := _visible_lines()
		var row := int((event.position.y - HEAD) / ROW)
		var idx := lines.size() - 1 - (SHOW - 1 - row)
		if row >= 0 and idx >= 0 and idx < lines.size():
			var e: Dictionary = lines[idx]
			if bool(e.get("has_pos", false)) and battle != null:
				battle.focus_camera(e["pos"])
				accept_event()
				return
		var rp: Variant = Radio.last_position()
		if rp != null and battle != null:
			battle.focus_camera(rp)
		accept_event()


func _visible_lines() -> Array:
	var now := Time.get_ticks_msec() / 1000.0
	var out: Array = []
	for e in Radio.log_lines:
		if now - float(e.get("start", now)) < LIFE:
			out.append(e)
	if out.size() > SHOW:
		out = out.slice(out.size() - SHOW)
	return out


func _draw() -> void:
	var lines := _visible_lines()
	var talking: bool = not Radio.current.is_empty()
	var mono := MilTheme.font_mono()
	var font := MilTheme.font_ui()
	if lines.is_empty() and not talking:
		# collapsed: one slim header line, takes almost no room
		draw_rect(Rect2(0, 0, size.x, 16), Color(0.03, 0.05, 0.05, 0.45))
		draw_rect(Rect2(0, 0, 3, 16), Color(MilTheme.AMBER, 0.5))
		draw_string(mono, Vector2(10, 12), "RADIO NET   [M] voice %s" % ("ON" if Radio.enabled else "MUTED"), HORIZONTAL_ALIGNMENT_LEFT, size.x - 14.0, 10, Color(MilTheme.DIM, 0.8))
		return
	var h := HEAD + float(SHOW) * ROW
	draw_rect(Rect2(0, 0, size.x, h), Color(0.03, 0.05, 0.05, 0.72))
	draw_rect(Rect2(0, 0, 3, h), Color(MilTheme.AMBER, 0.85))
	draw_string(mono, Vector2(10, 13), "RADIO NET  [SPACE] jump  [M] %s" % ("ON" if Radio.enabled else "MUTED"), HORIZONTAL_ALIGNMENT_LEFT, size.x - 70.0, 10, MilTheme.DIM)
	if talking:
		var t := Time.get_ticks_msec() / 90.0
		for i in 5:
			var bh := 3.0 + 7.0 * absf(sin(t * 0.7 + float(i) * 1.7))
			draw_rect(Rect2(size.x - 40.0 + float(i) * 7.0, 14.0 - bh, 4.0, bh), MilTheme.AMBER)
	var now := Time.get_ticks_msec() / 1000.0
	for i in lines.size():
		var e: Dictionary = lines[i]
		var row := SHOW - lines.size() + i
		var y := HEAD + float(row) * ROW
		var age := now - float(e.get("start", now))
		var a := clampf((LIFE - age) / 4.0, 0.0, 1.0)
		var is_now: bool = int(e.get("id", -1)) == int(Radio.current.get("id", -2))
		var col := MilTheme.TEXT
		if str(e.get("kind", "")) == "enemy":
			col = MilTheme.BAD
		elif int(e.get("prio", 0)) >= 3:
			col = MilTheme.WARN
		elif is_now:
			col = MilTheme.AMBER
		col.a = a
		if i > 0 or lines.size() == SHOW:
			draw_line(Vector2(8, y), Vector2(size.x - 8.0, y), Color(1, 1, 1, 0.05 * a), 1.0)
		var spk := str(e.get("speaker", "?"))
		var txt := str(e.get("text", ""))
		var who := "%s: " % spk if not txt.begins_with(spk) else ""
		var text_w := size.x - (62.0 if bool(e.get("has_pos", false)) else 20.0)
		draw_multiline_string(font, Vector2(10, y + 14.0), who + txt, HORIZONTAL_ALIGNMENT_LEFT, text_w, 12, 2, col)
		if bool(e.get("has_pos", false)):
			draw_string(mono, Vector2(size.x - 48.0, y + 14.0), Radio.grid_ref(e["pos"]), HORIZONTAL_ALIGNMENT_RIGHT, 40.0, 9, Color(MilTheme.AMBER_DIM, a))
