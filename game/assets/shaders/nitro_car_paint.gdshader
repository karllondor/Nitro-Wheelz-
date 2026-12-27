// Nitro Wheelz Car Factory paint (v0.2, factory GLB cars only; the Lada and
// RYU-32 keep diecast_paint.gdshader). Premium die-cast look in GL
// Compatibility without brightening the scene:
//  * body shading from the car's own geometry: surfaces facing up keep the
//    full colour, sides and lower panels fall off into a deeper, warmer tone
//    (readable light / shadow on a flat-lit studio or race track);
//  * deeper colour at grazing angles (paint depth) instead of a milky film;
//  * clear coat: the same studio soft boxes as the other cars, but sharper,
//    and only a thin fresnel sheen on the rest of the body;
//  * v0.3: the clear coat reflects a WORLD-space horizon (bright studio
//    above, dark floor below) instead of a vague view-space dome, so every
//    change of curvature (shoulder crease, bonnet crown, arch lips, bumper
//    corners) shows as a reflection line that moves with the car, like real
//    lacquered metal; shade stays golden (no olive / ochre shift).
//  * VISUALS 2.0: the coat mirrors the real scene (nitro_scene.gdshaderinc): the
//    sky, sun, hills and road of the current hour in a race, ceiling tubes in the
//    garage. Metal flakes glint up close, sills and arches sink into soft shade.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Car Factory geometry variants (v0.1.30): UV2.x = 0 on parts shared by
// every variant, n on parts that exist only in variant slot n (e.g. Lada
// RED = 1 exposed engine, WHITE = 2 closed bonnet). The other slot's faces
// collapse to a point here, so variants share one GLB / mesh / draw call.
// Meshes without UV2 (E30, wheels) read 0 = always visible.
#include "res://assets/shaders/nitro_paint.gdshaderinc"
uniform float variant_slot = 0.0;
varying vec3 local_pos;
varying vec3 world_pos;

void vertex() {
	local_pos = VERTEX;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (UV2.x > 0.5 && abs(UV2.x - variant_slot) > 0.25) {
		VERTEX = vec3(0.0);
	}
}

uniform vec4 paint : source_color = vec4(0.93, 0.70, 0.04, 1.0);
uniform float roughness : hint_range(0.0, 1.0) = 0.20;
uniform float metallic : hint_range(0.0, 1.0) = 0.0;
uniform float gloss : hint_range(0.0, 3.0) = 1.0;
uniform float rim : hint_range(0.0, 3.0) = 0.6;
uniform float glow : hint_range(0.0, 8.0) = 0.0;
uniform vec4 studio : source_color = vec4(0.97, 0.97, 1.0, 1.0);
uniform float road_reflection = 1.0;
uniform vec4 floor_tint : source_color = vec4(0.11, 0.11, 0.13, 1.0);
// 0 = flat colour; how much darker vertical / lower panels get.
uniform float body_shade : hint_range(0.0, 1.0) = 0.27;
// Warm shift of the shaded tone (keeps yellow golden, not olive).
uniform vec4 shade_tint : source_color = vec4(1.0, 0.94, 0.84, 1.0);
uniform float depth : hint_range(0.0, 1.0) = 0.24;
uniform float coat : hint_range(0.5, 3.0) = 1.4;
// v0.3 clear-coat horizon reflection.
uniform float horizon : hint_range(0.0, 2.0) = 1.0;
uniform float horizon_sharp : hint_range(0.01, 0.5) = 0.07;
// v0.1.30 livery: an RGBA texture in the paint's livery UV layout (box
// projection made by the Car Factory: sides, top, front, rear) laid over
// the paint colour. Off = the plain colour (CLEAN look).
uniform sampler2D livery_tex : source_color, hint_default_transparent, filter_linear_mipmap, repeat_disable;
uniform float livery_on : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 v = normalize(VIEW);
	vec3 nw = normalize((INV_VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float ndv = clamp(dot(n, v), 0.0, 1.0);
	vec4 lv = texture(livery_tex, UV);
	vec3 pc = mix(paint.rgb, lv.rgb, lv.a * livery_on);
	vec3 emission;
	ALBEDO = nitro_paint_base(pc, nw, ndv, local_pos.y, body_shade, shade_tint.rgb, depth, metallic);
	emission = nitro_clear_coat(pc, n, v, nw, INV_VIEW_MATRIX, world_pos, local_pos, ndv,
		metallic, gloss, rim, coat, horizon, roughness);
	EMISSION = emission * mix(road_reflection, 1.0, nitro_scene) + pc * glow * road_reflection;
	ROUGHNESS = roughness;
	METALLIC = metallic * 0.45;
	// The lacquer already mirrors the scene; a second broad lobe turned red into pink.
	SPECULAR = mix(0.5, 0.12, nitro_scene);
	CLEARCOAT = mix(1.0, 0.45, nitro_scene);
	CLEARCOAT_ROUGHNESS = 0.06;
}
