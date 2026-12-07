extends Node
## Small interface polish applied to EVERY button in the game (menus, dock, pause, editors):
## a pointing-hand cursor so it is obvious what is clickable. Hover / press looks stay in mil_theme.gd / hud.gd.
##
## Display (v13): the game is drawn on ONE fixed 1280 x 720 canvas that the engine scales to the window (stretch mode
## canvas_items, aspect keep). Nothing in the game changes the content size while running any more (that was what shifted
## the hover / click areas on a 1920 x 1080 screen). The window itself opens at 1920 x 1080 when the desktop is big enough,
## and F11 / Alt+Enter toggles real full screen (exactly 1.5x on a 1080p monitor).

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().node_added.connect(_on_node_added)
	call_deferred("_fit_window")


func _on_node_added(n: Node) -> void:
	if n is BaseButton:
		(n as BaseButton).mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


## Opens the window at 1920 x 1080 (or the biggest 16:9 size that fits the desktop). Smaller desktops keep 1280 x 720.
func _fit_window() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var win := get_window()
	if win == null or win.mode != Window.MODE_WINDOWED:
		return
	var usable: Rect2i = DisplayServer.screen_get_usable_rect(win.current_screen)
	var w := 1920
	var h := 1080
	if usable.size.x < w + 16 or usable.size.y < h + 48:
		w = mini(usable.size.x - 16, int(float(usable.size.y - 48) * 16.0 / 9.0))
		h = int(float(w) * 9.0 / 16.0)
	if w < 1280 or h < 720:
		return
	win.size = Vector2i(w, h)
	win.position = usable.position + (usable.size - Vector2i(w, h)) / 2


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var k := event as InputEventKey
	if not k.pressed or k.echo:
		return
	if k.keycode == KEY_F11 or (k.keycode == KEY_ENTER and k.alt_pressed):
		var win := get_window()
		if win.mode == Window.MODE_FULLSCREEN or win.mode == Window.MODE_EXCLUSIVE_FULLSCREEN:
			win.mode = Window.MODE_WINDOWED
			call_deferred("_fit_window")
		else:
			win.mode = Window.MODE_FULLSCREEN
		get_viewport().set_input_as_handled()
