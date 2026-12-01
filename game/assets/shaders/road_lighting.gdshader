// The production pavement texture and vertex tint, with a low-beam response
// calibrated for visibility at grazing angles in both driving cameras.
shader_type spatial;
render_mode cull_disabled, specular_disabled;

// QA A/B: retain the original material response when polish is disabled.
global uniform bool nitro_surface_polish;

uniform sampler2D pavement : source_color, filter_linear_mipmap_anisotropic, repeat_enable;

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

void fragment() {
    vec3 surface = texture(pavement, UV).rgb;
    vec2 footprint = fwidth(UV);
    // The same shader receives drift zones and dashes. Their unbound sampler
    // is white. Weight from the sampled binder leaves that white exactly alone.
    float binder = 1.0 - smoothstep(0.45, 0.9, surface.g);
    if (nitro_surface_polish && binder > 0.0) {
        // Track UVs repeat every 7 m. Two scales read as broad compaction and
        // fine exposed stones. Fade each to its mean before it goes subpixel.
        float span = max(footprint.x, footprint.y);
        float coarse = aggregate(UV * 7.0) * (1.0 - smoothstep(0.25, 0.75, span * 7.0));
        float grit = aggregate(UV * 37.0) * (1.0 - smoothstep(0.25, 0.75, span * 37.0));
        vec3 mineral = surface * vec3(1.12, 1.16, 1.16) * (1.0 + 0.12 * coarse + 0.25 * grit);
        surface = mix(surface, mineral, binder);
    }
    ALBEDO = surface * COLOR.rgb;
    ROUGHNESS = 0.96;
}

void light() {
    float signed_incidence = dot(normalize(NORMAL), LIGHT);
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
}
