// Nitro Wheelz Japan City facades (v0.1.27). Buildings are plain boxes;
// windows, shopfronts, ribbon glazing and curtain walls are drawn here so
// the city reads as varied architecture without window geometry.
//   UV.x = the building's base height (floors count from it),
//   UV.y = facade style:
//     0 plain (roofs, signs, parapets)   1 punched windows (residential)
//     2 office ribbon glazing            3 tower curtain wall
//     4 shop: shopfront + flats above    5 mansion: sliding doors
//     6 department store: tall slits     7 convenience store: glass front
// Window cells are 1.5 / 3 m modules counted from each face's own edge
// (UV2.x); buildings are multiples of 3 m, so windows never cut corners.
// Far away the pattern fades to its average colour (no shimmering).
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_back;
#include "res://assets/shaders/winter/cover.gdshaderinc"
#include "res://assets/shaders/nitro_scene.gdshaderinc"
global uniform bool nitro_surface_polish;
global uniform float nitro_night;       // 0 day .. 1 night: lamps, shops and windows switch on
// VISUALS 2.0 (set by terrain_scenery.gd on MEDIUM and up): textured walls, framed windows
// that mirror the sky, and lit rooms with real depth after dark.
uniform bool rich = false;
uniform sampler2D surface_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D macro_map : filter_linear_mipmap, repeat_enable;

uniform vec4 glass_dark : source_color = vec4(0.12, 0.16, 0.22, 1.0);
uniform vec4 glass_sky : source_color = vec4(0.56, 0.66, 0.80, 1.0);
uniform vec4 curtain : source_color = vec4(0.80, 0.76, 0.66, 1.0);

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

// One room behind a pane: p = point on the pane (m from the cell corner), size = cell,
// d = view ray in wall space (right, up, into the building).
vec3 room(vec2 p, vec2 size, vec3 d, float seed, float shop) {
	float deep = mix(3.4, 6.0, shop);
	vec3 inv = 1.0 / (abs(d) + 0.0005);
	float tx = (d.x > 0.0 ? size.x - p.x : p.x) * inv.x;
	float ty = (d.y > 0.0 ? size.y - p.y : p.y) * inv.y;
	float tz = deep * inv.z;
	float hit = min(tx, min(ty, tz));
	vec3 q = vec3(p, 0.0) + d * hit;
	vec3 lamp = mix(vec3(1.0, 0.62, 0.28), vec3(0.86, 0.93, 1.0), step(0.66, fract(seed * 7.31)));
	lamp = mix(lamp, vec3(1.0, 0.90, 0.74), shop * 0.75);
	vec3 paint_tone = mix(vec3(0.85, 0.78, 0.68), vec3(0.62, 0.72, 0.78), fract(seed * 3.7));
	vec3 c = paint_tone * 0.42;
	if (hit == ty) {
		c = d.y > 0.0 ? paint_tone * 0.72 : vec3(0.24, 0.15, 0.09);
		c += step(d.y, 0.0) * 0.0 + step(0.0, d.y) * 1.6 * smoothstep(0.55, 0.20, length((q.xz - vec2(size.x * 0.5, deep * 0.45)) / vec2(1.0, 0.7)));
	} else if (hit == tz) {
		// Shelves, pictures or a sofa line on the back wall.
		float shelf = step(0.62, fract(q.y / mix(2.7, 0.62, shop))) * step(q.y, size.y * 0.72);
		vec2 box = floor(vec2(q.x / 0.34, q.y / mix(2.7, 0.62, shop)));
		float goods = fract(sin(dot(box + seed * 17.0, vec2(12.9898, 78.233))) * 43758.5453);
		vec3 wares = 0.5 + 0.5 * cos(6.2831 * (goods + vec3(0.0, 0.33, 0.67)));
		c = mix(paint_tone * 0.62, wares * 0.75, mix(shelf * 0.35, shelf * 0.9, shop));
	}
	float fade = 1.0 / (1.0 + 0.10 * q.z * q.z);
	return c * lamp * mix(0.45, 1.0, q.y / size.y) * mix(1.0, fade, 0.5);
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float rect(vec2 f, vec2 lo, vec2 hi, vec2 aa) {
	vec2 a = smoothstep(lo - aa, lo + aa, f) * (1.0 - smoothstep(hi - aa, hi + aa, f));
	return a.x * a.y;
}

void fragment() {
	vec3 col = COLOR.rgb;
	vec3 n = normalize(wnrm);
	int style = int(UV.y + 0.5);
	float y = wpos.y - UV.x;
	float glass = 0.0;
	float wv = 0.5;
	vec2 cid = vec2(0.0);
	float tint = 0.0;
	vec2 cell_f = vec2(0.0);
	vec2 cell_size = vec2(3.0);
	vec2 cell_lo = vec2(0.0);
	vec2 cell_hi = vec2(1.0);
	vec2 cell_aa = vec2(0.01);
	float cell_far = 1.0;
	bool street_level = false;
	if (abs(n.y) < 0.5) {
		// Contact shade at the foot of every wall.
		col *= mix(0.80, 1.0, smoothstep(0.0, 5.0, y));
		if (style > 0) {
			vec2 t = normalize(vec2(-n.z, n.x));
			float h = dot(wpos.xz, t) - UV2.x;
			float M = 3.0;
			float F = 3.0;
			float g0 = 0.0;
			vec2 lo = vec2(0.24, 0.30);
			vec2 hi = vec2(0.76, 0.80);
			if (style == 2) {
				M = 1.5; F = 3.6; g0 = 4.2; lo = vec2(0.05, 0.26); hi = vec2(0.95, 0.80);
				if (y < g0) { F = g0; g0 = 0.0; lo = vec2(0.05, 0.04); hi = vec2(0.95, 0.80); }
			} else if (style == 3) {
				M = 1.5; F = 3.8; g0 = 6.0; lo = vec2(0.04, 0.10); hi = vec2(0.96, 0.96); tint = 1.0;
				if (y < g0) { F = g0; g0 = 0.0; lo = vec2(0.04, 0.03); hi = vec2(0.96, 0.75); }
			} else if (style == 4) {
				g0 = 4.0;
				if (y < g0) { F = g0; g0 = 0.0; lo = vec2(0.06, 0.06); hi = vec2(0.94, 0.66); }
			} else if (style == 5) {
				lo = vec2(0.10, 0.04); hi = vec2(0.90, 0.74);
			} else if (style == 6) {
				F = 4.5; g0 = 5.0; lo = vec2(0.42, 0.12); hi = vec2(0.58, 0.88);
				if (y < g0) { F = g0; g0 = 0.0; lo = vec2(0.06, 0.04); hi = vec2(0.94, 0.70); }
			} else if (style == 7) {
				M = 1.5; F = 3.4;
				lo = vec2(0.04, 0.04); hi = vec2(0.96, 0.78);
				if (y > F) { lo = vec2(2.0); hi = vec2(2.0); }
			}
			vec2 c = vec2(h / M, (y - g0) / F);
			vec2 f = fract(c);
			cid = floor(c);
			vec2 aa = vec2(fwidth(h) / M, fwidth(y) / F) * 0.75;
			glass = rect(f, lo, hi, aa);
			wv = clamp((f.y - lo.y) / max(hi.y - lo.y, 0.01), 0.0, 1.0);
			// Coverage average once a cell is only a few pixels wide.
			float far = smoothstep(0.12, 0.40, max(aa.x, aa.y));
			float cover = clamp((hi.x - lo.x) * (hi.y - lo.y), 0.0, 1.0);
			glass = mix(glass, cover * 0.85, far);
			cell_f = f;
			cell_size = vec2(M, F);
			cell_lo = lo;
			cell_hi = hi;
			cell_aa = aa;
			cell_far = far;
			street_level = y < 6.0 && (F > 3.9 || style == 7);
			wv = mix(wv, 0.5, far);
			if (y < 0.0 || f.y < 0.0) {
				glass = 0.0;
			}
		}
	}
	// Glass: dark with a sky gradient, a little different per window, some
	// with drawn curtains; curtain walls a cooler blue-green.
	float r = hash(cid + vec2(floor(wpos.x * 0.01), floor(wpos.z * 0.01)));
	vec3 g = mix(glass_dark.rgb, glass_sky.rgb, clamp(0.18 + 0.55 * wv + 0.22 * r, 0.0, 1.0));
	g = mix(g, g * vec3(0.80, 0.98, 1.02), tint);
	g = mix(g, curtain.rgb, step(0.84, hash(cid + vec2(3.1, 7.7))) * 0.55 * (1.0 - tint));
	ALBEDO = mix(col, g, glass);
	ROUGHNESS = mix(0.84, 0.16, glass);
	SPECULAR = mix(0.25, 0.65, glass);
	if (rich && nitro_surface_polish) {
		vec3 v = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
		float dist = length(VERTEX);
		float near = 1.0 - smoothstep(40.0, 150.0, dist);
		bool side = abs(n.y) < 0.5;
		vec2 along = normalize(vec2(-n.z, n.x) + vec2(0.00001, 0.0));
		vec2 uv = side ? vec2(dot(wpos.xz, along), wpos.y) : wpos.xz;
		vec3 wall = texture(surface_map, uv / 2.6).rgb;
		vec3 macro = texture(macro_map, uv / vec2(15.0, 27.0)).rgb;
		float streak = side ? texture(macro_map, vec2(uv.x / 3.1, uv.y / 39.0)).b : 0.0;
		vec3 body = col * mix(1.0, 0.66 + 0.68 * wall.b, 0.2 + 0.6 * near) * (0.80 + 0.36 * macro.r);
		body *= 1.0 - 0.30 * smoothstep(0.42, 0.85, streak);
		body *= mix(1.0, 0.72, smoothstep(0.30, 0.85, dot(body, vec3(0.333))));
		// Night: the moon barely reaches the street, shop light does.
		body *= mix(1.0, 0.30, nitro_night);
		vec3 lit = vec3(0.0);
		if (glass > 0.001) {
			// Frame and reveal around the pane.
			vec2 rim2 = min(cell_f - cell_lo, cell_hi - cell_f) * cell_size;
			float frame = (1.0 - smoothstep(0.05, 0.08, min(rim2.x, rim2.y))) * (1.0 - cell_far);
			float mull = (1.0 - smoothstep(0.02, 0.045, abs(cell_f.x - 0.5) * cell_size.x)) * (1.0 - cell_far) * step(1.6, cell_size.x);
			frame = max(frame, mull);
			float reveal = smoothstep(0.0, 0.30, (cell_hi.y - cell_f.y) * cell_size.y);
			vec3 mirror = nitro_reflection(reflect(-v, n), wpos, 0.03 + 0.10 * r);
			float fres = 0.16 + 0.84 * pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 4.0);
			vec3 pane = g * 0.30 * reveal;
			float shop = street_level ? 1.0 : 0.0;
			float seed = hash(cid * 1.7 + vec2(floor(wpos.x * 0.021), floor(wpos.z * 0.021)));
			float on = max(shop, step(0.52, seed)) * smoothstep(0.10, 0.55, nitro_night);
			if (on > 0.0) {
				vec3 inside = vec3(0.60, 0.42, 0.24) * mix(0.55, 1.0, seed);
				if (cell_far < 0.95) {
					vec3 d = vec3(dot(-v.xz, along), -v.y, max(dot(v, n), 0.02));
					vec3 deep_view = room(cell_f * cell_size, cell_size, d, seed, shop);
					// Drawn curtains glow instead.
					float drawn = step(0.80, fract(seed * 13.7)) * (1.0 - shop);
					deep_view = mix(deep_view, vec3(0.95, 0.62, 0.34) * (0.55 + 0.12 * sin(cell_f.x * 60.0)), drawn);
					inside = mix(deep_view, inside, cell_far);
				}
				lit += inside * on * mix(0.95, 1.55, shop) * (1.0 - frame);
			}
			ALBEDO = mix(body, mix(pane, vec3(0.055, 0.058, 0.066), frame), glass);
			lit += mirror * fres * mix(0.75, 0.35, on) * (1.0 - frame) * mix(1.0, reveal, 0.4);
			lit *= glass;
			ROUGHNESS = mix(0.88, 0.10, glass * (1.0 - frame));
			SPECULAR = mix(0.2, 0.6, glass);
		} else {
			ALBEDO = body;
			ROUGHNESS = 0.88;
			SPECULAR = 0.2;
		}
		// Street lamps and shop fronts wash the lower storeys.
		float street = side ? exp(-max(y, 0.0) / 5.5) : 0.0;
		lit += col * vec3(1.0, 0.60, 0.30) * street * (0.25 + 0.55 * macro.r) * 0.20 * nitro_night * (1.0 - glass);
		EMISSION = lit;
	}
	if (winter_cover) {
		vec3 pos = (INV_VIEW_MATRIX * vec4(VERTEX,1.0)).xyz;
		float up = normalize((INV_VIEW_MATRIX * vec4(NORMAL,0.0)).xyz).y;
		ALBEDO = accumulated_snow(ALBEDO,pos,up,0.88);
	}
}
