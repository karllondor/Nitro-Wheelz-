// The radiance source changes only on preset selection. Keep animation,
// camera coordinates and light built-ins out of this shader.
shader_type sky;

uniform vec4 zenith : source_color;
uniform vec4 middle : source_color;
uniform vec4 horizon : source_color;
uniform vec4 disc_color : source_color;
uniform vec3 to_light;
uniform bool moon;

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
    COLOR = mix(color, surface, disc);
}
