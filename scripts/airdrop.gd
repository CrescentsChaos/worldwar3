class_name Airdrop
extends Node2D
## A paratrooper or a supply crate falling on a parachute. It lands after `dur` seconds and hands the payload to the battle
## (Battle.land_paratrooper / Battle.land_crate). Drawn in code, no art needed.

var battle
var team := 0
var what := "para"            # para | crate
var payload: Dictionary = {}
var dur := 2.6
var start := Vector2.ZERO
var land := Vector2.ZERO
var age := 0.0
var _sway := 0.0


func _ready() -> void:
	z_as_relative = false
	z_index = 70
	position = start
	_sway = randf() * TAU


func _process(delta: float) -> void:
	age += delta
	var f := clampf(age / maxf(dur, 0.1), 0.0, 1.0)
	position = start.lerp(land, f) + Vector2(sin(age * 3.0 + _sway) * 5.0 * (1.0 - f), 0.0)
	queue_redraw()
	if age >= dur:
		if battle != null:
			if what == "crate":
				battle.land_crate(team, land, float(payload.get("supply", 100.0)))
			else:
				battle.land_paratrooper(team, payload, land)
		queue_free()


## Draws a picture centred on `c`, `width` pixels wide (height keeps the picture's proportions).
func _blit(tex: Texture2D, c: Vector2, width: float, mod: Color) -> void:
	var h := width * float(tex.get_height()) / maxf(float(tex.get_width()), 1.0)
	draw_texture_rect(tex, Rect2(c - Vector2(width, h) * 0.5, Vector2(width, h)), false, mod)


## Every part can be replaced by dropping a PNG in the sprites folder (Asset Manager > Sprites):
##   airdrop_canopy  airdrop_trooper  airdrop_crate  airdrop_shadow      (top-down, any size, transparent)
## Without a picture the parachute is drawn in code as before.
func _draw() -> void:
	var f := clampf(age / maxf(dur, 0.1), 0.0, 1.0)
	var tcol := SpriteLib.team_color(team)
	var tint: Color = SpriteLib.team_tint(team)
	var s := lerpf(1.5, 0.9, f)
	var open := clampf(age / 0.5, 0.0, 1.0)                    # canopy opens during the first half second
	# ground shadow gets closer as the load descends
	var shadow_tex: Texture2D = SpriteLib.get_optional("airdrop_shadow")
	if shadow_tex != null:
		_blit(shadow_tex, Vector2(10.0, 12.0) * (1.0 - f), 22.0 * s, Color(1, 1, 1, 0.6))
	else:
		draw_circle(Vector2(10.0, 12.0) * (1.0 - f), 5.0, Color(0, 0, 0, 0.28))
	var r := 12.0 * s * open
	var top := Vector2(0, -16.0 * s)
	var canopy_tex: Texture2D = SpriteLib.get_optional("airdrop_canopy")
	if open > 0.05:
		if canopy_tex != null:
			draw_line(top + Vector2(-r, 0), Vector2(0, 0), Color(0.1, 0.1, 0.1, 0.7), 1.0)
			draw_line(top + Vector2(r, 0), Vector2(0, 0), Color(0.1, 0.1, 0.1, 0.7), 1.0)
			_blit(canopy_tex, top, r * 2.4, tint)
		else:
			var pts := PackedVector2Array()
			for i in 11:
				var a := PI + PI * float(i) / 10.0
				pts.append(top + Vector2(cos(a) * r, sin(a) * r * 0.6))
			draw_colored_polygon(pts, Color(tcol.lightened(0.45), 0.92))
			draw_polyline(pts, Color(0.08, 0.08, 0.08, 0.8), 1.0)
			draw_line(top + Vector2(-r * 0.33, -r * 0.55), top + Vector2(-r * 0.33, 0), Color(0, 0, 0, 0.35), 1.0)
			draw_line(top + Vector2(r * 0.33, -r * 0.55), top + Vector2(r * 0.33, 0), Color(0, 0, 0, 0.35), 1.0)
			draw_line(top + Vector2(-r, 0), Vector2(0, 0), Color(0.1, 0.1, 0.1, 0.7), 1.0)
			draw_line(top + Vector2(r, 0), Vector2(0, 0), Color(0.1, 0.1, 0.1, 0.7), 1.0)
	if what == "crate":
		var crate_tex: Texture2D = SpriteLib.get_optional("airdrop_crate")
		if crate_tex != null:
			_blit(crate_tex, Vector2.ZERO, 14.0 * s, Color.WHITE)
		else:
			draw_rect(Rect2(-6, -4, 12, 10), Color(0.62, 0.5, 0.28))
			draw_rect(Rect2(-6, -4, 12, 10), Color(0.15, 0.12, 0.06), false, 1.0)
	else:
		var trooper_tex: Texture2D = SpriteLib.get_optional("airdrop_trooper")
		if trooper_tex != null:
			_blit(trooper_tex, Vector2.ZERO, 10.0 * s, tint)
		else:
			draw_circle(Vector2.ZERO, 3.6, tcol)
			draw_circle(Vector2.ZERO, 3.6, Color(0, 0, 0, 0.7), false, 1.0)
