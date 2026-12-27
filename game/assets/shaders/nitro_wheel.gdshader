// Nitro Wheelz Wheel Factory 2.0 material (NW_Wheel): every wheel, tyre,
// brake rotor and caliper of the v2 wheels in ONE shared material and ONE
// shared texture set (assets/cars/wheels/v2/nw_wheel_*.png): albedo, ORM
// (R = ambient occlusion, G = roughness, B = metallic) and a tangent-space
// normal map (tyre tread, sidewall ribs, baked LOD faces). The view-space
// studio reflection follows nitro_car_atlas.gdshader so polished lips and
// painted faces match the factory bodies in GL Compatibility, but here it is
// evaluated on the normal-mapped normal.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;

#include "res://assets/shaders/nitro_scene.gdshaderinc"
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float normal_strength : hint_range(0.0, 2.0) = 1.0;
uniform float ao_strength : hint_range(0.0, 1.0) = 1.0;
uniform float gloss : hint_range(0.0, 3.0) = 1.0;
uniform float rim : hint_range(0.0, 3.0) = 0.35;
uniform vec4 studio : source_color = vec4(0.97, 0.97, 1.0, 1.0);
uniform vec4 floor_tint : source_color = vec4(0.11, 0.11, 0.13, 1.0);
uniform float road_reflection = 1.0;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 base = texture(albedo_tex, UV).rgb;
	vec3 orm = texture(orm_tex, UV).rgb;
	float rough = orm.g;
	float metal = orm.b;
	vec3 nm = texture(normal_tex, UV).rgb * 2.0 - 1.0;
	nm.xy *= normal_strength;
	nm.z = sqrt(max(1.0 - dot(nm.xy, nm.xy), 0.0));
	NORMAL_MAP = nm * 0.5 + 0.5;
	vec3 n = normalize(TANGENT * nm.x + BINORMAL * nm.y + NORMAL * nm.z);
	vec3 v = normalize(VIEW);
	float ndv = clamp(dot(n, v), 0.0, 1.0);
	base = nitro_neutral_dark(base);
	vec3 rw = normalize((INV_VIEW_MATRIX * vec4(reflect(-v, n), 0.0)).xyz);
	vec3 env = nitro_reflection(rw, world_pos, rough);
	float f0 = mix(0.04, 0.86, metal);
	float fres = f0 + (1.0 - f0) * pow(1.0 - ndv, 5.0);
	vec3 tint = mix(vec3(1.0), base * 1.08 + 0.04, metal);
	float shine = gloss * mix(pow(1.0 - rough, 1.8), pow(1.0 - rough, 0.7), metal);
	float ao = mix(1.0, orm.r, ao_strength);
	float bright = smoothstep(0.10, 0.45, dot(base, vec3(0.333)));
	ALBEDO = base * (1.0 - metal * 0.62) * mix(1.0, nitro_exposure, bright);
	ROUGHNESS = rough;
	METALLIC = metal * 0.55;
	SPECULAR = mix(0.28, 0.5, metal);
	AO = ao;
	AO_LIGHT_AFFECT = 0.45;
	EMISSION = ((env * shine * fres + nitro_metal_fill(rw) * metal * mix(0.86, 0.62, nitro_scene)) * tint
		+ nitro_reflection(rw, world_pos, 0.8) * pow(1.0 - ndv, 4.0) * rim * 0.05 * (1.0 - rough))
		* mix(road_reflection, 1.0, nitro_scene) * ao * mix(1.0, ao, nitro_scene);
}
