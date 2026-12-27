// VISUALS 2.0: kerbs, concrete barriers and painted edge lines of a circuit. The
// colours still come from the track's own vertices; this adds the material:
// UV = (metres along the track, metres across or up). kind 0 = kerb, 1 = barrier,
// 2 = painted line. Lit, shadowed and tinted exactly like the standard material.
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://assets/shaders/nitro_scene.gdshaderinc"

uniform int kind = 0;
uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D concrete : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D macro_map : filter_linear_mipmap, repeat_enable;
varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
    world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    world_normal = MODEL_NORMAL_MATRIX * NORMAL;
}

void fragment() {
    vec3 paint = COLOR.rgb;
    float dist = length(VERTEX);
    float near = 1.0 - smoothstep(14.0, 55.0, dist);
    vec3 wn = normalize(world_normal);
    vec3 grain;
    float broad;
    float rough = 0.86;
    vec2 bump = vec2(0.0);
    vec3 along = normalize(vec3(-wn.z, 0.0, wn.x) + vec3(1e-4, 0.0, 0.0));
    if (kind == 1 && abs(wn.y) < 0.7) {
        // Upright face: metres along the wall and height above the road.
        vec2 p = vec2(UV.x, UV.y);
        grain = texture(concrete, vec2(p.x, -p.y) / 2.0).rgb;
        broad = texture(macro_map, vec2(p.x / 31.0, p.y / 9.0)).r;
        vec3 col = paint * (0.55 + 0.72 * grain.b) * (0.76 + 0.48 * broad);
        // Block joints every four metres with a chamfer that catches light.
        float j = abs(fract(p.x / 4.0 + 0.5) - 0.5) * 4.0;
        float aa = fwidth(p.x) + 0.004;
        col *= 1.0 - 0.72 * (1.0 - smoothstep(0.018, 0.018 + aa, j)) * near;
        // Rain streaks from the coping, splash dirt at the foot.
        float streak = texture(macro_map, vec2(p.x / 2.9, 0.21 + p.y * 0.012)).r;
        col *= 1.0 - 0.38 * smoothstep(0.50, 0.78, streak) * smoothstep(0.35, 1.25, p.y);
        float splash = (1.0 - smoothstep(0.02, 0.48, p.y + (broad - 0.5) * 0.30));
        col = mix(col, vec3(0.070, 0.056, 0.042), splash * 0.62);
        // Long tyre scuffs left by every car that kissed the wall.
        float scuff = texture(macro_map, vec2(p.x / 19.0, 0.55 + p.y * 0.40)).r;
        float zone = smoothstep(0.16, 0.26, p.y) * (1.0 - smoothstep(0.36, 0.44, p.y));
        col = mix(col, vec3(0.012), smoothstep(0.54, 0.74, scuff) * zone * 0.80);
        // Worn bright edge just below the coping.
        col *= 1.0 + 0.55 * smoothstep(1.262, 1.285, p.y);
        paint = col;
        bump = (grain.rg * 2.0 - 1.0) * near * 0.55;
        NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(along * bump.x + vec3(0.0, -bump.y, 0.0), 0.0)).xyz);
        rough = 0.88;
    } else {
        grain = texture(concrete, world_pos.xz / 2.0).rgb;
        broad = texture(macro_map, world_pos.xz / 11.0).r;
        bump = (grain.rg * 2.0 - 1.0) * near;
        float wear = smoothstep(0.52, 0.80, texture(macro_map, world_pos.zx / 4.7).r + (grain.b - 0.6) * 0.5);
        if (kind == 0) {
            // Cast rumble ribs across the kerb, then paint chips and rubber.
            float rib = fract(UV.x / 0.42);
            float fade = 1.0 - smoothstep(0.10, 0.24, fwidth(UV.x));
            float top = smoothstep(0.90, 0.98, wn.y);
            float groove = 1.0 - smoothstep(0.06, 0.13, abs(rib - 0.5));
            paint *= 0.80 + 0.32 * grain.b;
            paint *= 1.0 - 0.36 * groove * fade * top;
            float slope = (smoothstep(0.30, 0.46, rib) - smoothstep(0.54, 0.70, rib)) * sign(rib - 0.5);
            // Ribs run along UV.x; recover that direction from the derivatives.
            vec3 dir = normalize(dFdx(VERTEX) * dFdx(UV.x) + dFdy(VERTEX) * dFdy(UV.x) + vec3(1e-6));
            NORMAL = normalize(NORMAL + dir * slope * 0.55 * fade * top);
            paint = mix(paint, vec3(0.155, 0.150, 0.145), wear * 0.55);
            float rubber = texture(macro_map, vec2(UV.y * 0.31 + 0.13, UV.x / 47.0)).r;
            paint = mix(paint, vec3(0.018), smoothstep(0.48, 0.80, rubber + broad * 0.22 - 0.06) * 0.62 * top);
            rough = mix(0.66, 0.90, wear);
        } else if (kind == 1) {
            paint *= (0.62 + 0.60 * grain.b) * (0.80 + 0.40 * broad);
        } else {
            // Road paint sinks into the asphalt: stones show through where it is worn.
            paint *= 0.84 + 0.26 * grain.b;
            paint = mix(paint, vec3(0.050), wear * 0.62);
            rough = 0.62;
        }
        NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(bump.x, 0.0, bump.y, 0.0)).xyz * 0.30);
    }
    ALBEDO = paint * albedo.rgb;
    ROUGHNESS = rough;
    // Low sun ahead of the car must not bleach the kerb colours.
    SPECULAR = 0.08;
    if (nitro_scene > 0.5 && kind == 0) {
        // Gloss paint picks up a little sky at grazing angles.
        vec3 v = normalize(VIEW);
        vec3 r = (INV_VIEW_MATRIX * vec4(reflect(-v, NORMAL), 0.0)).xyz;
        EMISSION = nitro_race_reflection(vec3(r.x, abs(r.y), r.z), world_pos, 0.6)
            * pow(1.0 - clamp(dot(NORMAL, v), 0.0, 1.0), 4.0) * 0.16 * (1.0 - rough);
    }
}
