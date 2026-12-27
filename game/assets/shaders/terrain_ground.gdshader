// Nitro Wheelz terrain (v0.1.27): vertex-coloured ground (grass / forest
// floor / rock / snow / seasonal tint baked per vertex by the generator)
// plus, in the shader and without extra geometry:
//  * large-scale colour variation (no flat colour fields);
//  * rock strata on steep faces (horizontal bands broken by noise), strength
//    per region (limestone / granite / basalt), so cliffs read as rock;
//  * slope darkening and a softer, less glaring snow;
//  * world-space detail at two scales so close ground is not plastic.
//  * Japan City (city = 1): the street grid is PAINTED here (asphalt,
//    sidewalks with kerbs, centre / lane lines, zebra crossings), aligned
//    with the scenery's block grid, so streets cost no geometry and never
//    z-fight; vertex alpha masks them out near the race road, on the shore
//    and on the hills.
// GL Compatibility friendly (one texture).
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://assets/shaders/winter/cover.gdshaderinc"
#include "res://assets/shaders/winter/snow_pages.gdshaderinc"

global uniform bool nitro_surface_polish;
global uniform float nitro_scene;

uniform sampler2D detail : filter_linear_mipmap, repeat_enable;
// VISUALS 2.0 close-up layers, picked by the baked colour and the slope.
uniform bool rich = false;
uniform sampler2D grass_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D macro_map : filter_linear_mipmap, repeat_enable;
uniform float detail_strength : hint_range(0.0, 1.0) = 0.36;
uniform float macro_strength : hint_range(0.0, 1.0) = 0.22;
uniform float strata : hint_range(0.0, 1.0) = 0.5;
uniform float strata_scale : hint_range(0.2, 4.0) = 1.0;
uniform float slope_dark : hint_range(0.0, 1.0) = 0.22;
uniform float snow_soften : hint_range(0.0, 0.5) = 0.12;
uniform float city = 0.0;
uniform vec2 city_u = vec2(1.0, 0.0);
uniform vec2 city_pitch = vec2(72.0, 72.0);
uniform vec2 city_off = vec2(0.0, 0.0);
uniform float city_every = 3.0;
uniform vec2 city_phase = vec2(0.0, 0.0);
uniform float city_side_w = 12.0;
uniform float city_ave_w = 21.0;
uniform float city_walk = 2.8;
// Builder: buildability markers painted ON the ground (they used to be flat
// quads that sank into slopes). One texel per tile: rgb = colour, a = on.
uniform float tiles = 0.0;
uniform sampler2D tile_tex : filter_nearest, repeat_disable;
uniform vec2 tile_origin = vec2(-336.0, -448.0);
uniform vec2 tile_count = vec2(12.0, 16.0);
uniform float tile_size = 56.0;
varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

// Nearest street line on one grid axis: (offset from its centre, width, avenue).
vec3 street(float c, float pitch, float off, float phase) {
	float i = floor((c - off) / pitch + 0.5);
	float d = c - (off + i * pitch);
	float ave = mod(i - phase, city_every) < 0.5 ? 1.0 : 0.0;
	return vec3(d, mix(city_side_w, city_ave_w, ave), ave);
}

float band(float x, float half_w, float aa) {
	return 1.0 - smoothstep(half_w - aa, half_w + aa, abs(x));
}

vec3 city_ground(vec3 base_col, vec2 l) {
	vec3 sx = street(l.x, city_pitch.x, city_off.x, city_phase.x);   // street running along V
	vec3 sz = street(l.y, city_pitch.y, city_off.y, city_phase.y);   // street running along U
	float fx = max(fwidth(l.x), 0.02);
	float fz = max(fwidth(l.y), 0.02);
	float hx = sx.y * 0.5;
	float hz = sz.y * 0.5;
	float in_x = band(sx.x, hx, fx);
	float in_z = band(sz.x, hz, fz);
	float road_x = band(sx.x, hx - city_walk, fx);
	float road_z = band(sz.x, hz - city_walk, fz);
	float street_m = max(in_x, in_z);
	float asphalt = max(road_x, road_z);
	// Plaza / lot ground (lighter concrete) inside the blocks.
	vec3 col = mix(base_col, base_col * 1.12 + vec3(0.03), 0.6);
	vec2 tile = abs(fract(l * 0.5) - 0.5);
	float joint = smoothstep(0.47, 0.5, max(tile.x, tile.y)) * (1.0 - smoothstep(0.08, 0.2, max(fx, fz)));
	vec3 walk = vec3(0.60, 0.58, 0.55) * (1.0 - 0.10 * joint);
	col = mix(col, walk, street_m);
	// Kerb stones along the sidewalk edge.
	float kerb = max(band(abs(sx.x) - (hx - city_walk), 0.18, fx) * in_x * (1.0 - road_z),
		band(abs(sz.x) - (hz - city_walk), 0.18, fz) * in_z * (1.0 - road_x));
	col = mix(col, vec3(0.74, 0.73, 0.70), kerb);
	vec3 asph = vec3(0.21, 0.215, 0.23);
	col = mix(col, asph, asphalt);
	// Markings fade out before they alias.
	float lx = 1.0 - smoothstep(0.10, 0.30, fx);
	float lz = 1.0 - smoothstep(0.10, 0.30, fz);
	vec3 paint = vec3(0.90, 0.90, 0.86);
	float outside_z = 1.0 - band(sz.x, hz, fz);   // not inside the crossing street
	float outside_x = 1.0 - band(sx.x, hx, fx);
	// Centre lines: solid on avenues, dashed on side streets.
	float dash_x = mix(step(0.5, fract(l.y / 6.0)), 1.0, sx.z);
	float dash_z = mix(step(0.5, fract(l.x / 6.0)), 1.0, sz.z);
	float mk = band(sx.x, 0.09, fx) * dash_x * road_x * outside_z * lx;
	mk = max(mk, band(sz.x, 0.09, fz) * dash_z * road_z * outside_x * lz);
	// Avenue lane lines (dashed).
	float lane = hx - city_walk;
	mk = max(mk, band(abs(sx.x) - lane * 0.5, 0.07, fx) * sx.z * step(0.6, fract(l.y / 9.0)) * outside_z * lx);
	lane = hz - city_walk;
	mk = max(mk, band(abs(sz.x) - lane * 0.5, 0.07, fz) * sz.z * step(0.6, fract(l.x / 9.0)) * outside_x * lz);
	// Zebra crossings just before each crossing street.
	float zb_x = road_x * step(hz + 0.8, abs(sz.x)) * step(abs(sz.x), hz + 4.6) * step(0.5, fract(sx.x / 1.0)) * lx;
	float zb_z = road_z * step(hx + 0.8, abs(sx.x)) * step(abs(sx.x), hx + 4.6) * step(0.5, fract(sz.x / 1.0)) * lz;
	mk = max(mk, max(zb_x, zb_z));
	// Stop lines.
	mk = max(mk, road_x * band(abs(sz.x) - (hz + 5.4), 0.22, fz) * step(0.0, sx.x) * lx);
	mk = max(mk, road_z * band(abs(sx.x) - (hx + 5.4), 0.22, fx) * step(sz.x, 0.0) * lz);
	return mix(col, paint, clamp(mk, 0.0, 1.0) * 0.9);
}

void fragment() {
	vec3 n = normalize(wnrm);
	float slope = 1.0 - clamp(n.y, 0.0, 1.0);
	float a = texture(detail, wpos.xz / 41.0).r;
	float b = texture(detail, wpos.xz / 9.0).r;
	float m = texture(detail, wpos.xz / 330.0 + vec2(0.37, 0.11)).r;
	vec3 col = COLOR.rgb;
	// The yellow-green ground can outshine the road in direct sun. Pull
	// vegetation toward sage, preserving the baked soil, rock and snow hues.
	if (nitro_surface_polish) {
		float grass = smoothstep(0.015, 0.10, col.g - col.b) * smoothstep(0.0, 0.06, col.g - col.r);
		float green_luma = dot(col, vec3(0.299, 0.587, 0.114));
		col = mix(col, mix(col, vec3(green_luma), 0.33) * vec3(0.90, 0.84, 0.96), grass);
	}
	// Large-scale variation (meadows, patches).
	col *= 1.0 - macro_strength * 0.5 + macro_strength * m;
	// Rock strata on steep faces: bands along height, broken by noise.
	float rocky = smoothstep(0.30, 0.68, slope);
	float side = texture(detail, vec2(wpos.x + wpos.z, wpos.y * 1.7) / 29.0).r;
	float band = 0.5 + 0.5 * sin((wpos.y * 0.85 + side * 6.0) * strata_scale);
	col *= mix(1.0, 0.74 + 0.36 * band, rocky * strata);
	col *= 1.0 - slope_dark * smoothstep(0.15, 0.85, slope);
	// Snow: slightly greyed so peaks do not glare.
	float lum = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(col, col * (1.0 - snow_soften), smoothstep(0.70, 0.88, lum));
	if (city > 0.5) {
		vec2 v = vec2(-city_u.y, city_u.x);
		vec2 l = vec2(dot(wpos.xz, city_u), dot(wpos.xz, v));
		col = mix(col, city_ground(col, l), smoothstep(0.4, 0.9, COLOR.a));
	}
	if (tiles > 0.5) {
		vec2 cell = (wpos.xz - tile_origin) / tile_size;
		if (cell.x >= 0.0 && cell.y >= 0.0 && cell.x < tile_count.x && cell.y < tile_count.y) {
			vec4 tc = texture(tile_tex, (floor(cell) + 0.5) / tile_count);
			vec2 q = abs(fract(cell) - 0.5);
			float aa = max(fwidth(cell.x), 0.002) * 1.5;
			// Rounded square (30 % of the tile) with a light rim.
			float dq = length(max(q - vec2(0.11), 0.0)) - 0.04;
			float inside = 1.0 - smoothstep(-aa, aa, dq);
			float rim = (1.0 - smoothstep(-aa, aa, abs(dq + 0.012) - 0.010)) * inside;
			col = mix(col, tc.rgb, inside * 0.72 * tc.a);
			col = mix(col, vec3(1.0), rim * 0.35 * tc.a);
		}
	}
	float d = a * 0.6 + b * 0.4;
	ALBEDO = col * (1.0 - detail_strength * 0.5 + detail_strength * d);
	ROUGHNESS = mix(0.94, 0.82, rocky);
	SPECULAR = 0.18;
	if (rich && nitro_surface_polish && city < 0.5) {
		float dist = length(VERTEX);
		float near = 1.0 - smoothstep(35.0, 130.0, dist);
		float mid = 1.0 - smoothstep(160.0, 520.0, dist);
		vec2 m = wpos.xz;
		vec2 t = vec2(m.x * 0.83 - m.y * 0.56, m.x * 0.56 + m.y * 0.83);
		float broad = texture(macro_map, m / 47.0).r;
		float broader = texture(macro_map, t / 173.0).r;
		// Greenness of the baked colour: turf, otherwise soil, sand or scree.
		vec3 gw = pow(abs(n), vec3(5.0));
		gw /= gw.x + gw.y + gw.z;
		float turf = smoothstep(-0.015, 0.045, col.g - max(col.r * 0.94, col.b)) * (1.0 - rocky);
		// Banks beside a mountain road: side projections keep the blades from smearing.
		vec3 blades = mix(texture(grass_map, m / 5.0).rgb, texture(grass_map, t / 7.7).rgb, 0.42) * gw.y
			+ texture(grass_map, wpos.zy / 5.6).rgb * gw.x + texture(grass_map, wpos.xy / 5.6).rgb * gw.z;
		float g_level = dot(blades, vec3(0.30, 0.55, 0.15)) / 0.048;
		float s_level = dot(texture(gravel_map, m / 3.0).rgb * gw.y + texture(gravel_map, wpos.zy / 3.0).rgb * gw.x
			+ texture(gravel_map, wpos.xy / 3.0).rgb * gw.z, vec3(0.333)) / 0.106;
		// Steep faces: triplanar strata, ledges and fractures instead of smooth clay.
		vec3 w = pow(abs(n), vec3(4.0));
		w /= w.x + w.y + w.z;
		vec3 rx = texture(rock_map, wpos.zy / vec2(12.5, 9.0)).rgb;
		vec3 rz = texture(rock_map, wpos.xy / vec2(12.5, 9.0)).rgb;
		vec3 ry = texture(rock_map, wpos.xz / 12.5).rgb;
		vec3 rock = rx * w.x + ry * w.y + rz * w.z;
		float seams = texture(macro_map, vec2((wpos.x + wpos.z) / 53.0, wpos.y / 21.0)).r * w.x
			+ texture(macro_map, vec2((wpos.x - wpos.z) / 53.0, wpos.y / 21.0)).r * (1.0 - w.x);
		float ledge = abs(fract(wpos.y * 0.21 * strata_scale + seams * 2.4) - 0.5) * 2.0;
		float r_level = (0.45 + 0.85 * rock.b) * (0.70 + 0.55 * smoothstep(0.08, 0.55, ledge));
		float level = mix(mix(s_level, g_level, turf), r_level, rocky);
		vec3 base = ALBEDO;
		// Meadows: lush hollows, sun-bleached crowns.
		vec3 lush = base * vec3(0.66, 0.84, 0.58);
		vec3 dry = base * vec3(1.20, 1.04, 0.74);
		base = mix(base, mix(lush, dry, smoothstep(0.28, 0.72, broad * 0.6 + broader * 0.4)), 0.85 * (1.0 - rocky) * step(lum, 0.72));
		base *= 0.80 + 0.40 * broad;
		float amount = mix(near * 0.92, mid * 0.95, rocky);
		ALBEDO = base * mix(1.0, clamp(level, 0.18, 2.6), amount);
		vec2 relief = (rock.rg * 2.0 - 1.0) * rocky * mid;
		NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(relief.x, (ledge - 0.5) * 0.35 * rocky * mid, relief.y, 0.0)).xyz * 0.65);
	}
	if (nitro_surface_polish && !winter_cover) {
		// Baked colours were picked for a linear clip; the race grade is brighter.
		ALBEDO *= mix(1.0, 0.50, nitro_scene);
	}
	if (winter_cover) {
		vec3 pos = (INV_VIEW_MATRIX * vec4(VERTEX,1.0)).xyz;
		float up = normalize((INV_VIEW_MATRIX * vec4(NORMAL,0.0)).xyz).y;
		vec3 ground = ALBEDO;
		ALBEDO = accumulated_snow(ground,pos,up,0.96);
		if (snow_has_tracks) {
			vec3 deformation = snow_deformation(wpos);
			ALBEDO = snow_tint(ALBEDO, ground, deformation);
			NORMAL = snow_normal(wpos, NORMAL, mat3(VIEW_MATRIX), snow_relief(deformation));
		}
	}
}
