// Nitro Wheelz sea / stream: deep colour with a fresnel sky tint and slow
// world-space ripples (detail texture scrolled in two directions).
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
#include "res://assets/shaders/nitro_scene.gdshaderinc"

uniform vec4 deep : source_color = vec4(0.06, 0.20, 0.28, 1.0);
uniform vec4 shallow : source_color = vec4(0.16, 0.38, 0.42, 1.0);
uniform vec4 sky : source_color = vec4(0.75, 0.82, 0.88, 1.0);
uniform sampler2D detail : filter_linear_mipmap, repeat_enable;
// VISUALS 2.0: waves with real normals that mirror the sky, the hills and the sun.
uniform bool rich = false;
uniform sampler2D wave_map : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float r1 = texture(detail, wpos.xz / 60.0 + vec2(TIME * 0.006, TIME * 0.003)).r;
	float r2 = texture(detail, wpos.xz / 23.0 - vec2(TIME * 0.004, TIME * 0.007)).r;
	float ripple = r1 * 0.5 + r2 * 0.5;
	vec3 n = normalize(NORMAL);
	vec3 v = normalize(VIEW);
	float fres = pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 3.0);
	vec3 base = mix(deep.rgb, shallow.rgb, ripple * 0.6);
	ALBEDO = base;
	EMISSION = sky.rgb * fres * 0.35 + vec3(0.9) * smoothstep(0.78, 0.92, ripple) * 0.08;
	ROUGHNESS = 0.12;
	METALLIC = 0.0;
	SPECULAR = 0.6;
	if (rich) {
		float dist = length(VERTEX);
		vec2 w1 = texture(wave_map, wpos.xz / 19.0 + vec2(TIME * 0.021, TIME * 0.013)).rg - 0.5;
		vec2 w2 = texture(wave_map, wpos.zx / 7.3 - vec2(TIME * 0.034, TIME * 0.019)).rg - 0.5;
		vec2 slope = (w1 * 1.1 + w2 * 0.6) * mix(0.55, 0.10, smoothstep(40.0, 700.0, dist));
		vec3 nw = normalize(vec3(slope.x + (r1 - 0.5) * 0.10, 1.0, slope.y + (r2 - 0.5) * 0.10));
		vec3 vw = normalize((INV_VIEW_MATRIX * vec4(v, 0.0)).xyz);
		vec3 mirror = nitro_reflection(reflect(-vw, nw), wpos, 0.06);
		float f = 0.025 + 0.975 * pow(1.0 - clamp(dot(nw, vw), 0.0, 1.0), 5.0);
		NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
		float foam = smoothstep(0.80, 0.93, ripple);
		ALBEDO = mix(mix(deep.rgb, shallow.rgb, 0.25 + ripple * 0.5) * 0.42, vec3(0.62), foam * 0.5);
		EMISSION = mirror * f * 0.92;
		ROUGHNESS = 0.09;
		SPECULAR = 0.5;
	}
}
