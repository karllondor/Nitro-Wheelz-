// The production pavement texture and vertex tint, with a low-beam response
// calibrated for visibility at grazing angles in both driving cameras.
shader_type spatial;
render_mode cull_disabled, specular_disabled;

// QA A/B: retain the original material response when polish is disabled.
global uniform bool nitro_surface_polish;

uniform sampler2D pavement : source_color, filter_linear_mipmap_anisotropic, repeat_enable;

// VISUALS 2.0 asphalt. detail: RG normal, B stone tone (0.95 m tile). macro:
// R compaction, G cracks and tar seams, B stains (24 m tile).
#include "res://assets/shaders/nitro_scene.gdshaderinc"
uniform sampler2D road_detail : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D road_macro : filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool rich = false;
varying vec3 world_pos;
varying vec2 lane;
varying vec3 flat_normal;
varying float polish_gloss;

void vertex() {
    world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    // x = -1 (left edge) .. 1 (right edge); y = 2 + where the racing line runs.
    lane = UV2;
}

// Four neighbouring mineral samples per cell. Integer hashing keeps the pattern
// anchored at negative track coordinates too. No noise textures or extra passes.
float aggregate(vec2 p) {
    uvec2 cell = uvec2(ivec2(floor(p)));
    uvec4 h = (cell.x + uvec4(0u, 1u, 0u, 1u)) * 1597334677u
            ^ (cell.y + uvec4(0u, 0u, 1u, 1u)) * 3812015801u;
    h ^= h >> uvec4(16u);
    h *= 2246822519u;
    h ^= h >> uvec4(13u);
    vec4 corners = vec4(h >> uvec4(24u)) / 255.0 - 0.5;
    vec2 f = fract(p);
    vec2 w = f * f * (3.0 - 2.0 * f);
    return mix(mix(corners.x, corners.y, w.x), mix(corners.z, corners.w, w.x), w.y);
}

// Crushed stone, compaction, cracks, laid rubber and dusty edges.
vec3 rich_asphalt(vec3 blotches, inout vec3 normal, mat4 view, float dist, out float gloss) {
    vec2 m = world_pos.xz;
    vec3 fine = texture(road_detail, m / 0.95).rgb;
    vec3 macro = texture(road_macro, m / 24.0).rgb;
    // LOW saves two of the five samples.
    float wide = nitro_detail > 0.5 ? texture(road_macro, m.yx / 87.0 + vec2(0.31, 0.77)).r : 0.5;
    float near = 1.0 - smoothstep(7.0, 26.0, dist);
    // Neutral binder; a third of the original blotches keeps the known track tone.
    float tone = dot(blotches, vec3(0.333));
    vec3 base = mix(vec3(0.0365, 0.0360, 0.0368), vec3(tone) * vec3(0.99, 0.99, 1.03), 0.35) * 1.45;
    base *= 0.62 + 0.52 * macro.r + 0.26 * wide;
    float stone = mix(0.52, fine.b, 0.35 + 0.65 * near);
    vec3 color = base * (0.42 + 1.22 * stone);
    // Pale and warm chips stand out one by one close to the camera.
    color += vec3(0.060, 0.056, 0.050) * smoothstep(0.66, 0.92, fine.b) * near;
    color *= 1.0 - 0.60 * smoothstep(0.12, 0.75, macro.g) * (1.0 - smoothstep(30.0, 90.0, dist));
    gloss = 0.10 + 0.12 * smoothstep(0.55, 0.85, fine.b);
    float stain = macro.b * smoothstep(0.25, 0.7, wide);
    color *= 1.0 - 0.42 * stain;
    gloss += 0.42 * stain;
    if (lane.y > 0.5) {
        // Rubber builds up along the racing line in two streaky bands.
        float off = lane.x - (lane.y - 2.0);
        float streaks = nitro_detail > 0.5 ? texture(road_macro, vec2(lane.x * 0.83 + 0.11, 0.37 + (m.x + m.y) * 0.0009)).r : macro.r;
        float band = exp(-off * off * 8.5) * (0.55 + 0.45 * smoothstep(0.02, 0.16, abs(off)));
        float rubber = clamp(band * (0.25 + 1.25 * streaks) * (0.55 + 0.75 * macro.r), 0.0, 1.0);
        color = mix(color, vec3(0.0085, 0.0085, 0.0098) + color * 0.22, rubber * 0.66);
        gloss += 0.34 * rubber;
        // Dust and marbles collect off line, towards the kerbs.
        float dust = smoothstep(0.66, 0.99, abs(lane.x) + (macro.r - 0.5) * 0.30) * (1.0 - rubber);
        color = mix(color, vec3(0.105, 0.088, 0.068) * (0.62 + 0.75 * fine.b), dust * 0.40);
        gloss *= 1.0 - 0.8 * dust;
    }
    if (nitro_detail > 0.5) {
        vec2 bump = (fine.rg * 2.0 - 1.0) * near * (1.0 - 0.45 * smoothstep(0.2, 0.6, gloss));
        normal = normalize(normal + (view * vec4(bump.x, 0.0, bump.y, 0.0)).xyz * 0.30);
    }
    return color;
}

void fragment() {
    vec3 surface = texture(pavement, UV).rgb;
    flat_normal = NORMAL;
    polish_gloss = 0.0;
    vec2 footprint = fwidth(UV);
    // The same shader receives drift zones and dashes. Their unbound sampler
    // is white. Weight from the sampled binder leaves that white exactly alone.
    float binder = 1.0 - smoothstep(0.45, 0.9, surface.g);
    if (rich && nitro_surface_polish) {
        vec3 stones = NORMAL;
        float gloss;
        surface = rich_asphalt(surface, stones, VIEW_MATRIX, length(VERTEX), gloss);
        NORMAL = stones;
        polish_gloss = gloss;
        // Grazing sky sheen: far asphalt picks up the colour of the hour.
        vec3 v = normalize(VIEW);
        float grazing = pow(1.0 - clamp(dot(flat_normal, v), 0.0, 1.0), 4.0);
        // Invisible on the road right in front of the camera: skip the work there.
        float sheen = max(grazing - 0.02, 0.0) * (0.05 + 0.40 * polish_gloss);
        if (sheen > 0.0) {
            vec3 r = normalize((INV_VIEW_MATRIX * vec4(reflect(-v, mix(flat_normal, stones, 0.35)), 0.0)).xyz);
            EMISSION = nitro_race_reflection(vec3(r.x, abs(r.y), r.z), world_pos, 0.75) * sheen;
        }
    } else if (nitro_surface_polish && binder > 0.0) {
        // Track UVs repeat every 7 m. Two scales read as broad compaction and
        // fine exposed stones. Fade each to its mean before it goes subpixel.
        float span = max(footprint.x, footprint.y);
        float coarse = aggregate(UV * 7.0) * (1.0 - smoothstep(0.25, 0.75, span * 7.0));
        float grit = aggregate(UV * 37.0) * (1.0 - smoothstep(0.25, 0.75, span * 37.0));
        vec3 mineral = surface * vec3(1.12, 1.16, 1.16) * (1.0 + 0.12 * coarse + 0.25 * grit);
        surface = mix(surface, mineral, binder);
    }
    if (rich && nitro_surface_polish) {
        // A camera balances the light of the hour: sunset asphalt stays grey-violet
        // instead of turning into brown earth.
        vec3 sun = max(nitro_sun, vec3(0.001));
        surface *= mix(vec3(1.0), vec3(dot(sun, vec3(0.30, 0.55, 0.15))) / sun, 0.34 * smoothstep(1.15, 1.9, sun.r / sun.b));
    }
    ALBEDO = surface * COLOR.rgb;
    ROUGHNESS = 0.96;
}

void light() {
    // The low-beam response stays calibrated on the smooth road, not the stones.
    float signed_incidence = dot(normalize(LIGHT_IS_DIRECTIONAL ? NORMAL : flat_normal), LIGHT);
    float incidence = max(signed_incidence, 0.0);
    float spread = 0.153 + 0.18 * incidence;
    // Local headlights hit almost horizontally. Keep the near field bounded
    // and let the reflector's measured distance and cone falloff do the work.
    spread *= 1.0 - 0.76 * smoothstep(0.12, 0.42, incidence);
    // A hard step at 0.002 turned small normal differences into black
    // seams in the grazing beam. Preserve full response above that threshold
    // and fade continuously over the shallow horizon band (about 1.8 deg).
    // Spotlight range, cone and attenuation still bound the light.
    float horizon = smoothstep(-0.03, 0.002, signed_incidence);
    float response = LIGHT_IS_DIRECTIONAL ? incidence : spread * horizon;
    DIFFUSE_LIGHT += LIGHT_COLOR * (response * ATTENUATION / PI);
    if (LIGHT_IS_DIRECTIONAL && polish_gloss > 0.0 && nitro_detail > 0.5 && incidence > 0.0) {
        // Sun glitter on worn stone and rubber, shadowed like the diffuse light.
        vec3 h = normalize(LIGHT + VIEW);
        float lobe = pow(max(dot(normalize(NORMAL), h), 0.0), mix(14.0, 70.0, polish_gloss));
        float fresnel = 0.05 + 0.95 * pow(1.0 - max(dot(h, VIEW), 0.0), 5.0);
        SPECULAR_LIGHT += LIGHT_COLOR * (lobe * fresnel * polish_gloss * 2.4 * ATTENUATION * incidence);
    }
}
