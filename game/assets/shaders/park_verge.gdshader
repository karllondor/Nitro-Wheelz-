shader_type spatial;
render_mode unshaded, shadows_disabled;
#include "res://assets/shaders/winter/cover.gdshaderinc"

uniform sampler2D grass : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 shade : source_color = vec4(0.29, 0.33, 0.24, 1.0);
uniform vec4 light : source_color = vec4(0.41, 0.46, 0.29, 1.0);
uniform vec4 time_of_day_tint : source_color = vec4(1.0);
// VISUALS 2.0 close-up turf (set at bind time; never in winter or with polish off).
uniform bool rich = false;
uniform sampler2D grass_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D macro_map : filter_linear_mipmap, repeat_enable;
varying vec2 ground_position;

void vertex() {
    ground_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
    vec2 p = ground_position;
    float meadow = sin(p.x * 0.039 + sin(p.y * 0.022) * 1.65) * 0.20
        + sin(p.y * 0.036 - p.x * 0.017) * 0.17
        + sin((p.x + p.y) * 0.11) * 0.07 + 0.50;
    ALBEDO = time_of_day_tint.rgb * mix(shade.rgb, light.rgb, meadow) * (0.80 + texture(grass, p / 26.0).rgb * 0.48);
	if (rich) {
		vec2 t = vec2(p.x * 0.83 - p.y * 0.56, p.x * 0.56 + p.y * 0.83);
		float dist = length(VERTEX);
		float near = 1.0 - smoothstep(26.0, 110.0, dist);
		vec3 blades = mix(texture(grass_map, p / 5.0).rgb, texture(grass_map, t / 7.7).rgb, 0.42);
		float level = dot(blades, vec3(0.30, 0.55, 0.15)) / 0.048;
		float broad = texture(macro_map, p / 58.0).r * 0.6 + texture(macro_map, t / 151.0).r * 0.4;
		vec3 turf = mix(vec3(0.062, 0.088, 0.032), vec3(0.128, 0.128, 0.052), smoothstep(0.22, 0.82, broad));
		turf *= mix(1.0, clamp(level, 0.35, 2.2), 0.15 + 0.60 * near);
		ALBEDO = time_of_day_tint.rgb * turf * 1.55;
	}
	if (winter_cover) {
		vec3 pos = (INV_VIEW_MATRIX * vec4(VERTEX,1.0)).xyz;
		float up = normalize((INV_VIEW_MATRIX * vec4(NORMAL,0.0)).xyz).y;
		ALBEDO = time_of_day_tint.rgb * accumulated_snow(mix(shade.rgb,light.rgb,meadow),pos,up,0.96);
	}
}
