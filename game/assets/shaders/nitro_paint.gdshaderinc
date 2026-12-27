// VISUALS 2.0 lacquer shared by the factory paint and the textured A86 bodies.
#include "res://assets/shaders/nitro_scene.gdshaderinc"

float nitro_flake_hash(vec3 c) {
	vec3 q = fract(c * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

// height = metres above the road in the body's own space.
float nitro_body_shade(vec3 nw, float height) {
	float up = clamp(nw.y, -1.0, 1.0);
	return mix(0.30, 1.0, smoothstep(0.02, 0.58, height + 0.42 * max(up, 0.0) + 0.10 * min(up, 0.0)));
}

vec3 nitro_paint_base(vec3 pc, vec3 nw, float ndv, float height, float shade, vec3 shade_rgb, float deep, float metal) {
	float up = smoothstep(-0.60, 0.85, nw.y);
	vec3 base = pc * mix(1.0 - shade, 1.0, up) * mix(shade_rgb, vec3(1.0), up);
	// Shaded panels keep their chroma: golden, not muddy.
	float l = dot(base, vec3(0.299, 0.587, 0.114));
	base = mix(vec3(l), base, 1.0 + 0.16 * (1.0 - up) + 0.18 * nitro_scene);
	base = max(base, vec3(0.0));
	base *= mix(1.0, 1.0 - deep, pow(1.0 - ndv, 1.6));
	return base * (1.0 - metal * 0.35) * nitro_body_shade(nw, height) * nitro_exposure;
}

vec3 nitro_clear_coat(vec3 pc, vec3 n, vec3 v, vec3 nw, mat4 inv_view, vec3 wp, vec3 lp, float ndv,
		float metal, float gloss, float rim, float coat, float mirror, float rough) {
	vec3 r = normalize((inv_view * vec4(reflect(-v, n), 0.0)).xyz);
	vec3 env = nitro_reflection(r, wp, rough * 0.28) * mirror;
	float fres = 0.045 + 0.955 * pow(1.0 - ndv, 5.0);
	float shade = nitro_body_shade(nw, lp.y);
	vec3 result = env * mix(fres, 1.0, mix(0.060, 0.012, nitro_scene)) * gloss * (0.70 + 0.22 * coat);
	// The coloured base coat scatters a wide, soft copy of the surroundings.
	vec3 wide = nitro_reflection(normalize(mix(r, nw, 0.35)), wp, 0.62);
	result += wide * pc * (0.05 + 0.42 * metal) * gloss;
	result += wide * pow(1.0 - ndv, 4.0) * rim * 0.05;
	if (nitro_detail > 1.5) {
		// Metal flakes: one glint per 2.4 mm cell, gone before it is subpixel.
		vec3 cell = lp / 0.0024;
		float fade = 1.0 - smoothstep(0.35, 1.1, max(length(fwidth(cell)) * 0.5, 0.0));
		if (fade > 0.0) {
			float h = nitro_flake_hash(floor(cell));
			vec3 tilt = vec3(h, fract(h * 57.31), fract(h * 91.73)) - 0.5;
			float glint = pow(max(dot(normalize(r + tilt * 0.55), nitro_sun_dir), 0.0), 28.0)
				+ 0.20 * smoothstep(0.93, 1.0, h);
			result += (pc * 0.7 + 0.3) * glint * fade * (0.10 + 0.9 * metal)
				* mix(0.35, 1.0, nitro_scene) * (dot(nitro_sun, vec3(0.333)) * nitro_scene + 0.5 * (1.0 - nitro_scene));
		}
	}
	return result * mix(shade, 1.0, 0.25);
}
