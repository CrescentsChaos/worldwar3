class_name WaterSurface
extends Node2D
## All water of the battlefield (streams, rivers, lakes, sea) drawn as ONE shader surface.
##
## The shader reads a small image made from the tile grid (MapGrid.water_image(): signed distance to the shoreline +
## water depth per tile) and turns it into real water:
##   * smooth, slightly irregular coastlines (the tile edges are blurred into curves)
##   * depth colouring: shallows are light and show the bed, deep water is dark
##   * moving swells with sun glints, small chop, caustics in the shallows
##   * animated foam that rolls up the shore, wet sand on the bank
## Custom art still works: user://tiles/water_shallow.png, water_deep.png and river.png (see ASSET_GUIDE.md) are
## used as the surface colour underneath the animated lighting.

const SHADER_CODE := """
shader_type canvas_item;

uniform sampler2D grid_tex : filter_linear, repeat_disable;
uniform sampler2D deep_tex : filter_linear, repeat_enable;
uniform sampler2D shallow_tex : filter_linear, repeat_enable;
uniform sampler2D river_tex : filter_linear, repeat_enable;
uniform bool use_river_tex = false;
uniform vec2 deep_size = vec2(256.0);
uniform vec2 shallow_size = vec2(256.0);
uniform vec2 river_size = vec2(256.0);
uniform vec4 map_rect = vec4(0.0, 0.0, 6400.0, 2128.0);
uniform float max_d = 8.0;
uniform vec3 beach_col = vec3(0.42, 0.38, 0.27);
uniform vec3 bank_col = vec3(0.30, 0.25, 0.15);
uniform vec3 foam_col = vec3(0.86, 0.93, 0.93);
uniform vec3 tint = vec3(0.0);

varying vec2 wp;

float h21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	wp = VERTEX;
}

void fragment() {
	vec2 uv = (wp - map_rect.xy) / map_rect.zw;
	vec4 g = texture(grid_tex, uv);
	float t = TIME;
	// signed distance to the shoreline in tiles (positive = water), bent by noise so coasts are never straight
	float sd = (g.r - 0.5) * 2.0 * max_d;
	float wob = (vnoise(wp * 0.035) - 0.5) * 0.9 + (vnoise(wp * 0.11 + 5.0) - 0.5) * 0.35;
	float d = sd + wob;
	float water = smoothstep(-0.07, 0.07, d);
	float depth = clamp(g.g * (0.45 + 0.55 * smoothstep(-0.2, 2.4, d)), 0.0, 1.0);

	// wet sand / mud on the land side of the shoreline
	float wet = (1.0 - water) * smoothstep(-0.95, -0.05, d);
	float kind_hint = clamp(g.g * 2.0, 0.0, 1.0);
	vec3 wet_c = mix(bank_col, beach_col, smoothstep(0.6, 0.95, kind_hint));

	// surface colour
	vec3 sh = texture(shallow_tex, wp / shallow_size).rgb;
	vec3 dp = texture(deep_tex, wp / deep_size).rgb;
	vec3 base = mix(sh, dp, smoothstep(0.25, 0.9, depth));
	if (use_river_tex) {
		vec3 rv = texture(river_tex, wp / river_size).rgb;
		base = mix(rv, base, smoothstep(0.7, 0.95, depth));
	}
	base += tint;

	// swells (analytic slope of three crossing wave trains) + chop
	float amp = mix(0.45, 1.0, depth);
	float warp = vnoise(wp * 0.008 + vec2(t * 0.02, 0.0)) * 4.0;
	vec2 k1 = vec2(0.021, 0.013);
	vec2 k2 = vec2(-0.017, 0.026);
	vec2 k3 = vec2(0.043, -0.031);
	float p1 = dot(wp, k1) + t * 0.9 + warp;
	float p2 = dot(wp, k2) - t * 1.1 + warp * 0.7;
	float p3 = dot(wp, k3) + t * 1.7;
	vec2 grad = k1 * cos(p1) * 0.5 + k2 * cos(p2) * 0.4 + k3 * cos(p3) * 0.22;
	vec2 chop = vec2(vnoise(wp * 0.13 + vec2(t * 0.5, 0.0)), vnoise(wp * 0.13 + vec2(7.0, t * 0.45))) - 0.5;
	grad += chop * 0.06;
	vec3 n = normalize(vec3(-grad * amp * 14.0, 1.0));

	// sun
	vec3 L = normalize(vec3(-0.45, -0.55, 0.70));
	float diff = clamp(dot(n, L), 0.0, 1.0);
	vec3 H = normalize(L + vec3(0.0, 0.0, 1.0));
	float spec = pow(max(dot(n, H), 0.0), 70.0);
	vec3 col = base * (0.78 + 0.42 * diff);
	col *= mix(1.0, 0.84, depth);
	col += vec3(0.9, 0.96, 1.0) * spec * (0.25 + 0.45 * depth);

	// light patterns on the bed of the shallows
	float c1 = vnoise(wp * 0.055 + vec2(t * 0.15, -t * 0.12));
	float c2 = vnoise(wp * 0.07 - vec2(t * 0.1, t * 0.14) + 9.0);
	float caus = pow(abs(sin((c1 + c2) * 7.0)), 10.0);
	col += vec3(0.5, 0.7, 0.65) * caus * (1.0 - smoothstep(0.2, 0.75, depth)) * 0.22;

	// foam rolling up the shore
	float fb = 1.0 - smoothstep(0.0, 1.15, d);
	float fw = 0.5 + 0.5 * sin(d * 6.5 - t * (1.2 + depth * 0.8) + vnoise(wp * 0.07) * 6.0);
	float foam = fb * (0.25 + 0.75 * fw * fw) * mix(0.45, 1.0, depth);
	float rim = 1.0 - smoothstep(0.0, 0.35, abs(d - 0.1));
	foam = clamp(foam + rim * 0.35, 0.0, 1.0);
	col = mix(col, foam_col, foam * 0.75);

	vec3 outc = mix(wet_c, col, water);
	float a = max(water, wet * 0.85);
	COLOR = vec4(outc, a);
}
"""

static var _shader: Shader = null


func setup(biome: Dictionary, pal: Dictionary) -> void:
	z_index = -38
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER_CODE
	var mat := ShaderMaterial.new()
	mat.shader = _shader
	var tex := ImageTexture.create_from_image(MapGrid.water_image())
	mat.set_shader_parameter("grid_tex", tex)
	mat.set_shader_parameter("map_rect", Vector4(0.0, float(Water.Y_MIN), float(Water.W), float(Water.ROWS * Water.CELL)))
	mat.set_shader_parameter("max_d", MapGrid.SDF_MAX)
	var deep := TileLib.get_tile("water_deep")
	if deep != null:
		mat.set_shader_parameter("deep_tex", deep)
		var ds := deep.get_size() * TileLib.scale_of("water_deep")
		mat.set_shader_parameter("deep_size", Vector2(maxf(ds.x, 8.0), maxf(ds.y, 8.0)))
	var shallow := TileLib.get_tile("water_shallow")
	if shallow != null:
		mat.set_shader_parameter("shallow_tex", shallow)
		var ss := shallow.get_size() * TileLib.scale_of("water_shallow")
		mat.set_shader_parameter("shallow_size", Vector2(maxf(ss.x, 8.0), maxf(ss.y, 8.0)))
	var river := TileLib.get_tile("river")
	if river != null:
		mat.set_shader_parameter("river_tex", river)
		mat.set_shader_parameter("use_river_tex", true)
		var rs := river.get_size() * TileLib.scale_of("river")
		mat.set_shader_parameter("river_size", Vector2(maxf(rs.x, 8.0), maxf(rs.y, 8.0)))
	var wcfg: Dictionary = biome.get("water", {})
	var beach := TileLib._col(wcfg, "beach", Color(0.42, 0.38, 0.27))
	var bank := TileLib._col(wcfg, "river_bank", Color(0.30, 0.25, 0.15))
	var foam := TileLib._col(wcfg, "foam", Color(0.86, 0.93, 0.93))
	mat.set_shader_parameter("beach_col", Vector3(beach.r, beach.g, beach.b))
	mat.set_shader_parameter("bank_col", Vector3(bank.r, bank.g, bank.b))
	mat.set_shader_parameter("foam_col", Vector3(foam.r, foam.g, foam.b))
	var tn: Variant = pal.get("water_tint", null)
	if typeof(tn) == TYPE_ARRAY and (tn as Array).size() >= 3:
		var ta: Array = tn
		mat.set_shader_parameter("tint", Vector3(float(ta[0]), float(ta[1]), float(ta[2])))
	material = mat
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(-300.0, float(Water.Y_MIN) - 300.0, float(Water.W) + 600.0, float(Water.ROWS * Water.CELL) + 600.0), Color.WHITE)
