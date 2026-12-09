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
// Garage wheel-colour editor: painted texels (white in nw_wheel_paint.png) are re-tinted from the design's own
// paint colour (paint_ref) to paint_tint, keeping the baked shading (luminance ratio). paint_on = 0 -> untouched.
uniform sampler2D paint_mask : hint_default_black, filter_linear_mipmap, repeat_disable;
uniform vec4 paint_tint : source_color = vec4(1.0);
uniform vec4 paint_ref : source_color = vec4(0.5, 0.5, 0.5, 1.0);
uniform float paint_on = 0.0;

void fragment() {
	vec3 base = texture(albedo_tex, UV).rgb;
	if (paint_on > 0.5) {
		float pm = texture(paint_mask, UV).r;
		float lum_ref = max(dot(paint_ref.rgb, vec3(0.2126, 0.7152, 0.0722)), 0.008);
		float lum = dot(base, vec3(0.2126, 0.7152, 0.0722));
		vec3 painted = paint_tint.rgb * clamp(lum / lum_ref, 0.0, 1.6);
		base = mix(base, painted, pm);
	}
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
	vec3 r = reflect(-v, n);
	float key = smoothstep(0.90, 0.985, dot(r, normalize(vec3(-0.55, 0.62, 0.56))));
	float fill = smoothstep(0.86, 0.99, dot(r, normalize(vec3(0.70, 0.30, 0.65)))) * 0.45;
	float strip = smoothstep(0.075, 0.0, abs(r.y - 0.80 - r.x * 0.18)) * 0.55;
	vec3 rw = (INV_VIEW_MATRIX * vec4(r, 0.0)).xyz;
	float w = mix(0.025, 0.75, clamp(rough * 1.6, 0.0, 1.0));
	float hz = smoothstep(-w, w, rw.y + 0.03);
	vec3 sky = studio.rgb * (0.50 + 0.30 * smoothstep(0.1, 0.9, rw.y) + metal * 0.32);
	vec3 ground = floor_tint.rgb * mix(0.35, 1.0, rough) + metal * 0.02;
	vec3 env = studio.rgb * (key * 1.25 + fill + strip) + mix(ground, sky, hz);
	float f0 = mix(0.05, 0.85, metal);
	float fres = f0 + (1.0 - f0) * pow(1.0 - ndv, 4.0);
	vec3 tint = mix(vec3(1.0), base * 1.25 + 0.06, metal);
	float shine = gloss * pow(1.0 - rough, 1.6) * 1.35;
	float ao = mix(1.0, orm.r, ao_strength);
	ALBEDO = base * (1.0 - metal * 0.55);
	ROUGHNESS = rough;
	METALLIC = metal * 0.6;
	SPECULAR = 0.5;
	AO = ao;
	AO_LIGHT_AFFECT = 0.35;
	EMISSION = (env * tint * shine * mix(fres, 1.0, 0.18 + metal * 0.55)
		+ studio.rgb * pow(1.0 - ndv, 3.0) * rim * 0.22 * (1.0 - rough)) * road_reflection * ao;
}
