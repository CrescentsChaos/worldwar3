class_name FlagRect
extends Control
## A flag as a UI control (top bar, scoreboard, prematch). Set faction_id (or call set_team) and it draws itself.

var faction_id := ""
var team := 0
var waving := false
var _t := 0.0


func _init(p_size: Vector2 = Vector2(30, 20)) -> void:
	custom_minimum_size = p_size
	size = p_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_team(t: int) -> void:
	team = t
	set_faction(Flags.faction_of(t))


func set_faction(fid: String) -> void:
	if fid == faction_id:
		return
	faction_id = fid
	queue_redraw()


func set_waving(on: bool) -> void:
	waving = on
	set_process(on)


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2(1, 1), size - Vector2(2, 2))
	if waving:
		# leave room for the ripple
		r = Rect2(Vector2(2, size.y * 0.12), Vector2(size.x - 3.0, size.y * 0.72))
		Flags.draw_waving(self, r, faction_id, _t, team)
	else:
		Flags.draw(self, r, faction_id, team)
