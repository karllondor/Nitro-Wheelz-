// Nitro Wheelz Car Factory atlas material: every opaque non-paint part of a
// factory car (trim, chrome, lamps, interior, tyres, rims) in ONE material,
// so a whole car body costs paint + atlas + glass draw calls. The textures
// come from the GLB (albedo, ORM: G = roughness, B = metallic, emission).
// The same view-space studio reflection as diecast_paint.gdshader keeps the
// die-cast look consistent with the other cars in GL Compatibility.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;

// Car Factory geometry variants (v0.1.30): UV2.x = 0 on parts shared by
// every variant, n on parts that exist only in variant slot n (e.g. Lada
// RED = 1 exposed engine, WHITE = 2 closed bonnet). The other slot's faces
// collapse to a point here, so variants share one GLB / mesh / draw call.
// Meshes without UV2 (E30, wheels) read 0 = always visible.
#include "res://assets/shaders/nitro_scene.gdshaderinc"
uniform float variant_slot = 0.0;
varying vec3 world_pos;
uniform bool road_lights_enabled = false;
uniform vec2 road_lamp_limits = vec2(-1.88, 1.82);
uniform vec2 road_lamp_levels = vec2(0.0);
uniform float road_reflection = 1.0;
// Issue #109 (A86 cars): lamp TAGS instead of the position masks above. The
// Car Factory recipe writes a lamp id into UV2.y of every lamp face (Blender
// VariantMask y = tag; glTF flips V, so tag = 1 - UV2.y): 1 main headlamp,
// 2 fog, 3 tail / brake, 4 indicator / marker, 5 reverse. Off (default) for
// every other car, which keeps their calibrated position-based lamps.
uniform bool lamp_tags = false;
uniform vec3 lamp_main_rgb : source_color = vec3(1.0, 0.91, 0.74);
uniform vec3 lamp_fog_rgb : source_color = vec3(1.0, 0.78, 0.12);
uniform vec3 lamp_tail_rgb : source_color = vec3(0.85, 0.022, 0.032);
uniform vec3 lamp_indicator_rgb : source_color = vec3(1.0, 0.46, 0.04);
uniform vec3 lamp_reverse_rgb : source_color = vec3(0.95, 0.95, 0.92);
// main, fog, tail (0.52 = position, 1 = brake), indicator; reverse separately.
uniform vec4 lamp_tag_levels = vec4(0.0);
uniform float lamp_reverse_level = 0.0;
varying vec3 part_position;
varying float lamp_tag;

void vertex() {
	part_position = VERTEX;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	lamp_tag = lamp_tags ? floor(1.5 - UV2.y) : 0.0;
	if (UV2.x > 0.5 && abs(UV2.x - variant_slot) > 0.25) {
		VERTEX = vec3(0.0);
	}
}

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap, repeat_disable;
uniform sampler2D emission_tex : source_color, hint_default_black, filter_linear_mipmap, repeat_disable;
uniform float gloss : hint_range(0.0, 3.0) = 1.0;
uniform float rim : hint_range(0.0, 3.0) = 0.35;
uniform float emission_energy : hint_range(0.0, 8.0) = 1.6;
uniform vec4 studio : source_color = vec4(0.97, 0.97, 1.0, 1.0);
uniform vec4 floor_tint : source_color = vec4(0.11, 0.11, 0.13, 1.0);

void fragment() {
	vec3 base = texture(albedo_tex, UV).rgb;
	vec3 orm = texture(orm_tex, UV).rgb;
	float rough = orm.g;
	float metal = orm.b;
	vec3 n = normalize(NORMAL);
	vec3 v = normalize(VIEW);
	float ndv = clamp(dot(n, v), 0.0, 1.0);
	base = nitro_neutral_dark(base);
	// Polished lips, chrome and lenses mirror the scene; rubber and fabric only
	// take a faint, blurred sheen at grazing angles.
	vec3 rw = normalize((INV_VIEW_MATRIX * vec4(reflect(-v, n), 0.0)).xyz);
	vec3 env = nitro_reflection(rw, world_pos, rough);
	float f0 = mix(0.04, 0.86, metal);
	float fres = f0 + (1.0 - f0) * pow(1.0 - ndv, 5.0);
	vec3 tint = mix(vec3(1.0), base * 1.10 + 0.05, metal);
	float shine = gloss * mix(pow(1.0 - rough, 1.8), pow(1.0 - rough, 0.7), metal);
	float shade = mix(0.42, 1.0, smoothstep(0.04, 0.50, part_position.y + 0.25 * max(rw.y, 0.0)));
	// Wheels are drawn around their own hub: height says nothing about their metal.
	shade = mix(shade, 1.0, metal);
	ALBEDO = base * (1.0 - metal * 0.62) * shade * mix(1.0, nitro_exposure, smoothstep(0.10, 0.45, dot(base, vec3(0.333))));
	ROUGHNESS = rough;
	METALLIC = metal * 0.55;
	SPECULAR = mix(0.28, 0.5, metal);
	vec3 baked = texture(emission_tex, UV).rgb;
	vec3 fixture = baked * emission_energy;
	float daylight_rear_lens = 0.0;
	if (road_lights_enabled && !lamp_tags && abs(part_position.x) > 0.25) {
		if (part_position.z < road_lamp_limits.x && part_position.y > 0.37 && part_position.y < 0.78) {
			float lens = smoothstep(0.019, 0.14, min(baked.r, min(baked.g, baked.b)));
			fixture = mix(fixture, vec3(1.0, 0.91, 0.74) * lens * road_lamp_levels.x, step(0.004, lens));
		}
		if (part_position.z > road_lamp_limits.y && part_position.y > 0.38 && part_position.y < 0.79) {
			float lens = smoothstep(0.004, 0.053, baked.r - max(baked.g, baked.b) * 1.65);
			vec3 lamp = vec3(0.85, 0.022, 0.032) * road_lamp_levels.y;
			lamp.gb += vec2(0.085, 0.065) * smoothstep(0.25, 1.0, road_lamp_levels.y);
			// DAY has a stronger direct sun than before. Treat the rear lens as
			// dark optical glass, not a brightly reflective red body panel.
			// Preserve the existing DAWN/GOLDEN HOUR/NIGHT calibration.
			if (road_reflection >= 0.99) {
				daylight_rear_lens = step(0.004, lens);
				float stop_level = smoothstep(0.52, 1.0, road_lamp_levels.y);
				lamp = mix(lamp, vec3(2.4, 0.035, 0.045), stop_level);
			}
			fixture = mix(fixture, lamp * lens, step(0.004, lens));
		}
	}
	if (lamp_tags && lamp_tag > 0.5) {
		float t = lamp_tag;
		vec3 lamp = vec3(0.0);
		if (t < 1.5) { lamp = lamp_main_rgb * lamp_tag_levels.x * 3.2; }
		else if (t < 2.5) { lamp = lamp_fog_rgb * lamp_tag_levels.y * 2.4; }
		else if (t < 3.5) {
			lamp = lamp_tail_rgb * lamp_tag_levels.z;
			if (road_reflection >= 0.99) {
				daylight_rear_lens = 1.0;
				lamp = mix(lamp, lamp_tail_rgb * 2.8, smoothstep(0.52, 1.0, lamp_tag_levels.z));
			}
		}
		else if (t < 4.5) { lamp = lamp_indicator_rgb * lamp_tag_levels.w * 2.0; }
		else { lamp = lamp_reverse_rgb * lamp_reverse_level * 2.2; }
		// an unlit lens keeps a faint glint of its own colour (no fake glow)
		fixture = baked * emission_energy * 0.25 + lamp;
	}
	ALBEDO *= mix(1.0, 0.12, daylight_rear_lens);
	SPECULAR *= mix(1.0, 0.12, daylight_rear_lens);
	METALLIC *= 1.0 - daylight_rear_lens;
	EMISSION = (env * shine * fres + nitro_metal_fill(rw) * metal * mix(0.66, 0.60, nitro_scene)) * tint * shade * mix(road_reflection, 1.0, nitro_scene)
		* mix(1.0, 0.08, daylight_rear_lens) + fixture;
}
