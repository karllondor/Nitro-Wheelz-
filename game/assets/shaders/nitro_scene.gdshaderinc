// VISUALS 2.0: the scene every glossy material reflects. race_environment.gd
// writes these project-wide values once per time of day (linear colours); the
// garage and menus keep the project defaults (nitro_scene = 0: a lit studio).
// No probes, no screen reads: a few dozen instructions that also run on phones.
global uniform float nitro_scene;       // 0 studio, 1 race
global uniform float nitro_detail;      // 0 LOW, 1 MEDIUM, 2 HIGH, 3 ULTRA
global uniform float nitro_exposure;    // paint albedo scale: display colours are brighter than real paint
global uniform vec3 nitro_sky_top;
global uniform vec3 nitro_sky_mid;
global uniform vec3 nitro_sky_low;
global uniform vec3 nitro_land;
global uniform vec3 nitro_floor;
global uniform vec3 nitro_sun;
global uniform vec3 nitro_sun_dir;

// d = world direction, p = world position, rough 0 (mirror) .. 1.
vec3 nitro_race_reflection(vec3 d, vec3 p, float rough) {
    float soft = mix(0.012, 0.55, rough);
    vec3 sky = mix(nitro_sky_low, nitro_sky_mid, smoothstep(0.0, 0.30, d.y));
    sky = mix(sky, nitro_sky_top, smoothstep(0.16, 0.85, d.y));
    // Broad cloud banks: they slide over the panels as the car turns and moves.
    vec2 q = d.xz / (0.35 + abs(d.y)) + p.xz * 0.004;
    float bank = sin(q.x * 2.7 + sin(q.y * 1.9) * 1.3) * sin(q.y * 2.3 + sin(q.x * 1.4));
    sky *= 1.0 + 0.30 * smoothstep(mix(0.05, -0.8, rough), mix(0.55, 1.0, rough), bank) * smoothstep(0.05, 0.4, d.y);
    // Treetops, stands and hills stream past along the flanks.
    vec2 h = d.xz / max(length(d.xz), 0.001);
    float u = h.x * 6.0 - h.y * 5.0 + dot(p.xz, vec2(-h.y, h.x)) * 0.045;
    float line = 0.085 + 0.045 * sin(u) * sin(u * 0.43 + 1.0) + 0.022 * sin(u * 3.1 + 0.5);
    float down = smoothstep(0.03, -0.45, d.y);
    vec3 land = mix(nitro_land, nitro_floor, down);
    vec3 env = mix(land, sky, smoothstep(line - soft, line + soft, d.y));
    // The halo of the sun or moon; its hard core comes from the real light.
    float s = max(dot(d, nitro_sun_dir), 0.0);
    env += nitro_sun * (0.16 * pow(s, mix(48.0, 5.0, rough)) + 0.05 * pow(s, 6.0));
    return env;
}

// Detailing bay: three long ceiling tubes and a light line along the walls with true
// parallax, violet and amber washes from the garage plate, a dark polished floor.
vec3 nitro_studio_reflection(vec3 d, vec3 p, float rough) {
    float soft = mix(0.02, 0.60, rough);
    vec3 wall = mix(vec3(0.115, 0.100, 0.170), vec3(0.330, 0.310, 0.430), smoothstep(-0.02, 0.60, d.y));
    wall += vec3(0.44, 0.15, 0.95) * 0.55 * smoothstep(0.35, 1.0, dot(d, normalize(vec3(-0.92, 0.22, 0.30))));
    wall += vec3(1.0, 0.46, 0.20) * 0.60 * smoothstep(0.62, 1.0, dot(d, normalize(vec3(0.74, 0.16, 0.62))));
    // A big soft panel faces the camera side and opens up chrome and flat doors.
    wall += vec3(0.90, 0.93, 1.0) * 0.62 * smoothstep(0.30, 0.95, dot(d, normalize(vec3(0.25, 0.42, 0.88))));
    float flat_len = max(length(d.xz), 0.05);
    float bw = 0.030 + rough * 0.45;
    float line = smoothstep(bw, bw * 0.25, abs(d.y / flat_len - (1.75 - p.y) / 4.4));
    wall += vec3(0.95, 0.96, 1.0) * line * mix(1.9, 0.30, sqrt(rough));
    vec3 env = mix(vec3(0.030, 0.026, 0.042), wall, smoothstep(-soft, soft, d.y + 0.01));
    if (d.y > 0.02) {
        vec2 c = p.xz + d.xz * ((3.3 - p.y) / d.y);
        float w = 0.12 + rough * 0.9;
        float glow = 0.0;
        for (int i = -1; i <= 1; i++) {
            glow += smoothstep(w, w * 0.35, abs(c.x - float(i) * 1.55));
        }
        float ends = smoothstep(4.6, 4.1 - rough, abs(c.y));
        env += vec3(0.96, 0.97, 1.0) * glow * ends * mix(4.2, 0.50, sqrt(rough)) * smoothstep(0.02, 0.18, d.y);
    }
    return env;
}

vec3 nitro_reflection(vec3 d, vec3 p, float rough) {
    if (nitro_scene > 0.5) {
        return nitro_race_reflection(d, p, rough);
    }
    return nitro_studio_reflection(d, p, rough);
}

// Metals have next to no diffuse colour. This broad fill stands in for the light that
// bounces between spokes, lip and arch, so silver stays silver when it faces the dark.
vec3 nitro_metal_fill(vec3 d) {
    float up = smoothstep(-0.75, 0.65, d.y);
    if (nitro_scene > 0.5) {
        return mix(nitro_floor * 2.2 + nitro_sky_low * 0.10, min((nitro_sky_mid + nitro_sky_low) * 0.46, vec3(0.50)), up)
            + nitro_sun * 0.05;
    }
    return mix(vec3(0.26, 0.255, 0.30), vec3(1.02, 1.02, 1.10), up);
}

// Black rubber and trim were authored slightly blue; coloured light should tint
// them, not the texture.
vec3 nitro_neutral_dark(vec3 c) {
    float l = dot(c, vec3(0.299, 0.587, 0.114));
    return mix(c, vec3(l), 0.80 * (1.0 - smoothstep(0.02, 0.12, l)));
}
