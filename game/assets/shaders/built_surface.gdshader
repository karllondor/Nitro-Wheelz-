// VISUALS 2.0: everything that is built or broken out of rock. The vertex colours stay
// the design; this adds what a flat colour cannot show:
//  kind 0  concrete and plaster: pores, formwork joints, rain streaks, dirt at the foot
//  kind 1  rock: fractured faces, darker cracks, lichen on top
//  kind 2  painted steel: scuffs, faded tops, a soft reflection of the sky
// One dominant-axis projection (2 samples), so it costs about as much as a textured
// StandardMaterial3D.
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://assets/shaders/nitro_scene.gdshaderinc"
uniform int kind = 0;
uniform float self_light = 0.0;
uniform sampler2D surface_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D macro_map : filter_linear_mipmap, repeat_enable;
varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 n = normalize(world_normal);
	vec3 a = abs(n);
	bool top = a.y > max(a.x, a.z);
	vec2 uv = top ? world_pos.xz : (a.x > a.z ? world_pos.zy : world_pos.xy);
	float dist = length(VERTEX);
	float near = 1.0 - smoothstep(45.0, 160.0, dist);
	vec3 col = COLOR.rgb;
	float up = smoothstep(0.25, 0.85, n.y);
	float rough = 0.86;
	vec3 emit = vec3(0.0);
	if (kind == 1) {
		vec3 rock = texture(surface_map, uv / vec2(5.2, 3.9)).rgb;
		float macro = texture(macro_map, uv / 31.0).r;
		float tone = mix(0.62, 0.40 + 1.05 * rock.b, 0.25 + 0.75 * near);
		col *= tone * (0.72 + 0.56 * macro) * 1.35;
		col = mix(col, col * vec3(0.86, 1.02, 0.62), up * 0.55 * smoothstep(0.40, 0.70, macro));
		vec3 bump = vec3(rock.r - 0.5, 0.0, rock.g - 0.5) * near * 1.1;
		NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(bump, 0.0)).xyz);
		rough = 0.93;
	} else {
		vec3 wall = texture(surface_map, uv / 2.6).rgb;
		vec3 macro = texture(macro_map, uv / vec2(13.0, 23.0)).rgb;
		// Rain runs down from ledges: the pattern is stretched along the wall.
		float streak = texture(macro_map, vec2(uv.x / 3.1, uv.y / 34.0)).b * (1.0 - up);
		float luma = dot(col, vec3(0.299, 0.587, 0.114));
		if (kind == 0) {
			float joint = 0.0;
			if (!top) {
				vec2 panel = abs(fract(uv / vec2(4.8, 2.4)) - 0.5);
				vec2 w = fwidth(uv / vec2(4.8, 2.4)) + 0.004;
				joint = max(smoothstep(0.5 - w.x * 1.6, 0.5 - w.x * 0.3, panel.x), smoothstep(0.5 - w.y * 1.6, 0.5 - w.y * 0.3, panel.y));
				joint *= near * smoothstep(0.10, 0.30, luma);
			}
			col *= mix(1.0, 0.62 + 0.76 * wall.b, 0.25 + 0.60 * near);
			col *= mix(1.0, 0.74 + 0.44 * macro.r, 0.9);
			col *= 1.0 - 0.34 * smoothstep(0.42, 0.85, streak) - 0.30 * joint;
			col = mix(col, col * vec3(0.93, 0.95, 0.88), 0.6);
			vec2 bump = (wall.rg - 0.5) * near * 0.55;
			NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(top ? vec3(bump.x, 0.0, bump.y) : (a.x > a.z ? vec3(0.0, bump.y, bump.x) : vec3(bump.x, bump.y, 0.0)), 0.0)).xyz);
		} else {
			float scuff = smoothstep(0.52, 0.80, macro.r) * smoothstep(0.40, 0.75, wall.b);
			col *= 0.88 + 0.20 * macro.r;
			col = mix(col, mix(vec3(luma), vec3(0.20, 0.13, 0.09), 0.45) * 0.9, scuff * 0.30);
			col *= 1.0 - 0.24 * smoothstep(0.45, 0.85, streak);
			rough = 0.42 + 0.30 * scuff + 0.12 * macro.r;
			vec3 v = normalize(VIEW);
			vec3 r = normalize((INV_VIEW_MATRIX * vec4(reflect(-v, normalize(NORMAL)), 0.0)).xyz);
			float fres = 0.04 + 0.60 * pow(1.0 - clamp(dot(normalize(NORMAL), v), 0.0, 1.0), 4.0);
			emit = nitro_reflection(r, world_pos, rough) * fres * (1.0 - rough);
		}
	}
	ALBEDO = col * mix(1.0, 0.72, smoothstep(0.30, 0.85, dot(col, vec3(0.333))));
	ROUGHNESS = rough;
	SPECULAR = kind == 2 ? 0.45 : 0.18;
	EMISSION = emit + col * self_light;
}
