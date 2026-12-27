// The radiance source changes only on preset selection. Keep animation,
// camera coordinates and light built-ins out of this shader.
shader_type sky;

uniform vec4 zenith : source_color;
uniform vec4 middle : source_color;
uniform vec4 horizon : source_color;
uniform vec4 disc_color : source_color;
uniform vec3 to_light;
uniform bool moon;
// VISUALS 2.0 horizon. 0 restores the plain gradient.
uniform float ridges = 1.0;
uniform float energy = 1.0;
uniform float vivid = 1.0;
uniform vec3 tint = vec3(1.0);
uniform vec4 ridge_far_color : source_color = vec4(0.42, 0.56, 0.70, 1.0);
uniform vec4 ridge_near_color : source_color = vec4(0.16, 0.25, 0.19, 1.0);
uniform vec4 snow_color : source_color = vec4(0.95, 0.96, 1.0, 1.0);
#include "res://assets/shaders/horizon_ridges.gdshaderinc"

float star_hash(vec2 cell) {
    vec3 p = fract(cell.xyx * vec3(0.1031, 0.1030, 0.0973));
    p += dot(p, p.yzx + 33.33);
    return fract((p.x + p.y) * p.z);
}

float starlight(vec3 ray) {
    float row = (0.5 + asin(clamp(ray.y, -1.0, 1.0)) / PI) * 100.0;
    float columns = max(1.0, floor(200.0 * sin(PI * (floor(row) + 0.5) / 100.0)));
    vec2 grid = vec2(fract(atan(ray.z, ray.x) / TAU + 0.5) * columns, row);
    vec2 cell = floor(grid);
    float h = star_hash(cell);
    if (h < 0.91) {
        return 0.0;
    }
    vec2 centre = 0.25 + 0.5 * vec2(star_hash(cell + 37.0), star_hash(cell + 91.0));
    float radius = mix(0.036, 0.073, star_hash(cell + 11.0));
    float dist = length(fract(grid) - centre);
    return (1.0 - smoothstep(radius * 0.45, radius + 0.047, dist))
        * smoothstep(0.02, 0.23, ray.y) * mix(0.13, 0.43, star_hash(cell + 19.0));
}

// Nearer layers are darker and sharper; each one sinks into the horizon haze.
vec3 mountains(vec3 color, vec3 ray, float el) {
    vec2 dir = normalize(ray.xz);
    float a = atan(dir.y, dir.x);
    float aa = 0.0011;
    vec3 haze = horizon.rgb;
    // Lit from the sun's side: compare the slope with the light's azimuth.
    float sun_side = dot(vec2(-dir.y, dir.x), to_light.xz);
    float facing = clamp(0.5 - 0.5 * dot(dir, normalize(to_light.xz + 1e-4)), 0.0, 1.0);

    // The wooded foreground also closes the gap under the end of the ground plane.
    float crown = ridge_near(a) + 0.0030 * ridge_peak(a, 230.0, 0.3) + 0.0024 * ridge_peak(a, 401.0, 1.7);
    float mid_top = 0.0;
    // Ground hides most of the forest and nothing rises above RIDGE_LIMIT: only
    // the thin band between them pays for the layers behind.
    if (el < crown + aa) {
        mid_top = moon ? ridge_mid(a) : 0.0;
    }
    if (el > crown - aa) {
        float cone = ridge_landmark(dir, a);
        if (cone > 0.0) {
            float x = dot(dir, vec2(-LANDMARK_DIR.y, LANDMARK_DIR.x));
            float gullies = sin(a * 95.0 + sin(el * 210.0) * 0.8) * 0.5 + 0.5;
            float flank = clamp(0.62 + sign(x) * sun_side * 0.42, 0.25, 1.0);
            vec3 rock = mix(ridge_far_color.rgb, middle.rgb, 0.30);
            float line = 0.092 + 0.013 * gullies + 0.007 * sin(a * 41.0 + 1.0) + 0.006 * sin(a * 233.0);
            vec3 body = mix(rock * (0.80 + 0.25 * flank), snow_color.rgb * (0.66 + 0.40 * flank) * (0.92 + 0.08 * gullies),
                smoothstep(line - 0.006, line + 0.010, el));
            body = mix(haze, body, smoothstep(-0.02, 0.13, el) * 0.80);
            color = mix(color, body, 1.0 - smoothstep(cone - aa, cone + aa, el));
        }
        float far_top = ridge_far(a);
        float slope = (ridge_far(a + 0.004) - far_top) * 9.0;
        vec3 far_body = ridge_far_color.rgb * (0.90 + clamp(slope * sun_side, -0.28, 0.45) + 0.14 * facing);
        far_body = mix(haze, far_body, 0.34 + 0.40 * smoothstep(0.0, 0.10 * ridge_scale + 0.001, el));
        color = mix(color, far_body, 1.0 - smoothstep(far_top - aa, far_top + aa, el));

        mid_top = ridge_mid(a);
        vec3 mid_body = mix(ridge_far_color.rgb, ridge_near_color.rgb, 0.62);
        mid_body = mix(haze, mid_body * (0.95 + 0.20 * facing), 0.60 + 0.24 * smoothstep(0.0, 0.05, el));
        color = mix(color, mid_body, 1.0 - smoothstep(mid_top - aa, mid_top + aa, el));

    }
    vec3 near_body = mix(haze, ridge_near_color.rgb, 0.80);
    color = mix(color, near_body, 1.0 - smoothstep(crown - aa, crown + aa, el));
    if (moon) {
        // Villages below the hills: sparse warm windows.
        vec2 grid = vec2(a * 260.0, el * 330.0);
        vec2 cell = floor(grid);
        float h = star_hash(cell + 7.0);
        float town = smoothstep(0.45, 0.9, sin(a * 3.0 + 0.7) * 0.5 + 0.5);
        float lit = step(0.90, h) * town * step(el, max(mid_top * 0.55, crown)) * step(0.001, el);
        float spot = 1.0 - smoothstep(0.10, 0.42, length(fract(grid) - 0.5));
        color += mix(vec3(1.0, 0.62, 0.28), vec3(0.72, 0.84, 1.0), step(0.965, h)) * spot * lit * 0.85;
    }
    return color;
}

void sky() {
    vec3 ray = EYEDIR;
    float up = max(ray.y, 0.0);
    vec3 color = mix(horizon.rgb, middle.rgb, smoothstep(0.0, 0.23, up));
    color = mix(color, zenith.rgb, smoothstep(0.10, 0.88, up));
    color *= 1.0 - 0.68 * smoothstep(0.0, 0.42, -ray.y);
    float radius = moon ? 0.025 : 0.021;
    // Chord distance remains well conditioned near the centre of a small disc.
    float distance_to_light = length(ray - to_light);
    float disc = 1.0 - smoothstep(radius - 0.0015, radius + 0.0015, distance_to_light);
    float halo = exp(-distance_to_light * (moon ? 16.0 : 5.6));
    if (moon && ray.y > 0.02) {
        color += vec3(0.78, 0.86, 1.0) * starlight(ray);
    }
    color = mix(color, disc_color.rgb, halo * (moon ? 0.22 : 0.57));
    vec3 surface = disc_color.rgb;
    if (moon && disc > 0.0) {
        vec3 east = normalize(cross(vec3(0.0, 1.0, 0.0), to_light));
        vec2 uv = vec2(dot(ray, east), dot(ray, cross(to_light, east))) / radius;
        float maria = smoothstep(-0.6, 0.9, sin(uv.x * 7.0 + sin(uv.y * 4.0)) * cos(uv.y * 5.0));
        surface *= 1.0 - 0.16 * maria - 0.14 * smoothstep(0.62, 1.0, length(uv));
    }
    color = mix(color, surface, disc);
    if (ridges > 0.5) {
        // Warm band where the sun meets the haze, then the mountains over it.
        float low = exp(-abs(ray.y) * 9.0);
        color = mix(color, disc_color.rgb, low * exp(-distance_to_light * 2.2) * (moon ? 0.10 : 0.38));
        float el = ray.y / max(length(ray.xz), 0.0001);
        if (el < RIDGE_LIMIT) {
            color = mountains(color, ray, el);
        }
    }
    // The filmic curve pales bright colours: hand it a richer sky.
    COLOR = max(mix(vec3(dot(color, vec3(0.2126, 0.7152, 0.0722))), color, vivid), vec3(0.0)) * tint * energy;
}
