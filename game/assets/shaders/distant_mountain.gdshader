// VISUALS 2.0: the low-poly summits around NITRO WHEELZ PARK. The facets stay; the
// surface gets forest on the feet, ledges and gullies on the walls, snow that clings to
// flat ground above a ragged line, and air between the mountain and the camera.
shader_type spatial;
render_mode diffuse_burley, specular_disabled;
#include "res://assets/shaders/nitro_scene.gdshaderinc"
uniform sampler2D rock_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D macro_map : filter_linear_mipmap, repeat_enable;
uniform float snow_line = 118.0;
varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec3 n = normalize(world_normal);
	vec3 w = pow(abs(n), vec3(3.0));
	w /= w.x + w.y + w.z;
	vec3 rx = texture(rock_map, world_pos.zy / vec2(78.0, 56.0)).rgb;
	vec3 rz = texture(rock_map, world_pos.xy / vec2(78.0, 56.0)).rgb;
	vec3 ry = texture(rock_map, world_pos.xz / 78.0).rgb;
	vec3 rock = rx * w.x + ry * w.y + rz * w.z;
	vec2 along = vec2(world_pos.x + world_pos.z, world_pos.x - world_pos.z);
	float gully = texture(macro_map, vec2(along.x / 210.0, world_pos.y / 520.0)).r * 0.6
		+ texture(macro_map, vec2(along.y / 170.0, world_pos.y / 460.0) + 0.31).r * 0.4;
	float fine = rock.b;
	vec3 stone = mix(vec3(0.075, 0.082, 0.112), vec3(0.205, 0.205, 0.230), smoothstep(0.18, 0.78, fine * 0.7 + gully * 0.45));
	vec3 wood = mix(vec3(0.020, 0.036, 0.026), vec3(0.046, 0.066, 0.034), texture(macro_map, world_pos.xz / 38.0).r);
	float tree_line = 46.0 + (gully - 0.5) * 70.0 + (fine - 0.5) * 24.0;
	vec3 col = mix(wood, stone, smoothstep(-9.0, 9.0, world_pos.y - tree_line));
	float drift = world_pos.y - snow_line - (gully - 0.5) * 120.0 - (fine - 0.5) * 34.0;
	float snow = smoothstep(-5.0, 7.0, drift);
	col = mix(col, vec3(0.62, 0.67, 0.76), snow);
	ALBEDO = col;
	ROUGHNESS = 0.95;
	vec3 relief = vec3(rock.r - 0.5, 0.0, rock.g - 0.5) * mix(1.5, 0.45, snow)
		+ vec3(gully - 0.5, 0.0, 0.5 - gully) * 1.1;
	NORMAL = normalize((VIEW_MATRIX * vec4(n + relief, 0.0)).xyz);
	// Aerial perspective toward the horizon colour of the current time of day.
	float air = 1.0 - exp(-length(VERTEX) / 2300.0);
	air = clamp(air * mix(1.25, 0.65, smoothstep(0.0, 200.0, world_pos.y)), 0.0, 0.80);
	ALBEDO *= 1.0 - air;
	EMISSION = mix(nitro_sky_low, nitro_sky_mid, 0.35) * air * 0.42;
}
