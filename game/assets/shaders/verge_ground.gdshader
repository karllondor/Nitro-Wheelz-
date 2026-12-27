// VISUALS 2.0: grass field and packed-earth shoulder around a circuit, lit and
// shadowed. World-space mapping; close blades / pebbles hand over to broad mowing
// bands, dry patches and the original tile before they alias.
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled;
#include "res://assets/shaders/nitro_scene.gdshaderinc"

uniform bool shoulder = false;
uniform bool blend_to_grass = false;
uniform vec4 albedo : source_color = vec4(1.0);
uniform vec2 base_scale = vec2(1.0);
uniform sampler2D base : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel_map : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D macro_map : filter_linear_mipmap, repeat_enable;
varying vec3 world_pos;
varying vec2 lane;
varying flat float art_mean;

void vertex() {
    world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    lane = UV2;
    art_mean = max(dot(textureLod(base, vec2(0.5), 20.0).rgb, vec3(0.299, 0.587, 0.114)), 0.01);
}

vec3 turf(vec2 m, float dist) {
    float near = 1.0 - smoothstep(22.0, 85.0, dist);
    vec3 blades = texture(grass_map, m / 5.0).rgb;
    // A turned, larger copy breaks the tile up.
    vec2 t = vec2(m.x * 0.83 - m.y * 0.56, m.x * 0.56 + m.y * 0.83);
    if (nitro_detail > 1.5) {
        blades = mix(blades, texture(grass_map, t / 7.7).rgb, 0.42);
    }
    float patch_a = texture(macro_map, m / 61.0).r;
    float patch_b = texture(macro_map, t / 149.0 + vec2(0.4, 0.1)).r;
    float level = dot(blades, vec3(0.30, 0.55, 0.15)) / 0.048;
    // Colour lives in the broad pattern, contrast in the blades.
    vec3 lush = vec3(0.062, 0.083, 0.027);
    vec3 dry = vec3(0.128, 0.118, 0.046);
    vec3 deep = vec3(0.036, 0.056, 0.020);
    vec3 col = mix(deep, lush, smoothstep(0.22, 0.62, patch_a));
    col = mix(col, dry, smoothstep(0.50, 0.86, patch_b * 0.62 + patch_a * 0.38) * 0.62);
    vec3 tinted = col * mix(1.0, level, 0.92);
    tinted = mix(tinted, blades * 1.7, 0.28);
    return mix(col * 0.98, tinted, 0.25 + 0.75 * near);
}

void fragment() {
    vec2 m = world_pos.xz;
    float dist = length(VERTEX);
    vec3 col;
    if (shoulder) {
        vec3 old = texture(base, UV).rgb * COLOR.rgb;
        vec3 gravel = texture(gravel_map, m / 3.0).rgb;
        float patch_a = texture(macro_map, m / 17.0).r;
        float g = dot(gravel, vec3(0.333)) / 0.106;
        // The region's own soil colour, the pebbles' relief.
        vec3 soil = mix(old, vec3(dot(old, vec3(0.333))), 0.30) * 0.86;
        col = mix(soil * g, gravel * 1.05, 0.34) * (0.66 + 0.62 * patch_a);
        if (blend_to_grass && lane.y > 0.5) {
            // Turf creeps over the outer metre in ragged tongues.
            float edge = smoothstep(0.835, 0.975, abs(lane.x) + (patch_a - 0.5) * 0.17 + (g - 1.0) * 0.016);
            col = mix(col, turf(m, dist), edge);
        }
    } else {
        // The owner's grass picture gives the field its broad pattern and blossoms.
        vec3 art = texture(base, UV * base_scale).rgb;
        float art_level = dot(art, vec3(0.299, 0.587, 0.114)) / art_mean;
        col = turf(m, dist) * mix(1.0, clamp(art_level, 0.45, 2.0), 0.55);
        float blossom = smoothstep(0.02, 0.10, art.r - art.g) * smoothstep(0.02, 0.10, art.b - art.g);
        col = mix(col, art * 1.1, blossom * 0.85);
    }
    ALBEDO = col * albedo.rgb;
    ROUGHNESS = 0.96;
}
