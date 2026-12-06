#ifdef PROJECT_CLOUD_SHADOWS
uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
#endif
// Linear RGBA data: cumulus density, two sun-facing slopes, high-layer wisps.
uniform sampler2D noise_map : repeat_enable, filter_linear_mipmap;
uniform vec3 to_light;
uniform vec2 seed_offset;
uniform float phase_seconds;
uniform float coverage;
uniform float opacity;
uniform float shadow_strength;
uniform vec4 cloud_base : source_color;
uniform vec4 cloud_top : source_color;
const float CLOUD_HEIGHT = 650.0;

varying vec3 view_ray;
varying vec3 ray_origin;
varying vec2 bank_offset;
varying vec2 wisp_offset;
#ifdef PROJECT_CLOUD_SHADOWS
varying vec4 projected_uv;
varying vec4 projected_uv_ray;
#endif

vec2 upper_uv(vec2 uv) {
    return vec2(dot(uv, vec2(0.68, 0.73)), dot(uv, vec2(-0.73, 0.68)) * 1.62);
}

vec4 field_uv(vec2 metres) {
    return vec4(metres / 1080.0, upper_uv(metres / 471.0));
}

void vertex() {
    vec4 near_view = INV_PROJECTION_MATRIX * vec4(VERTEX.xy, 1.0, 1.0);
    vec3 near_point = near_view.xyz / near_view.w;
    bool ortho = PROJECTION_MATRIX[3][3] > 0.5;
    vec3 eye_ray = ortho ? vec3(0.0, 0.0, -1.0) : near_point / -near_point.z;
    view_ray = mat3(INV_VIEW_MATRIX) * eye_ray;
    ray_origin = CAMERA_POSITION_WORLD;
    if (ortho) {
        ray_origin += mat3(INV_VIEW_MATRIX) * vec3(near_point.xy, 0.0);
    }
    bank_offset = (seed_offset - vec2(5.4, 1.9) * phase_seconds) / 1080.0;
    wisp_offset = upper_uv((seed_offset - vec2(2.2, -2.8) * phase_seconds) / 471.0);
    #ifdef PROJECT_CLOUD_SHADOWS
        // Project the view-ray origin and slope along sunlight once per vertex.
        // A depth sample then locates the true receiver, including bridge decks.
        vec2 sun_slope = to_light.xz / max(to_light.y, 0.001);
        projected_uv = field_uv(ray_origin.xz + (CLOUD_HEIGHT - ray_origin.y) * sun_slope)
            + vec4(bank_offset, wisp_offset);
        projected_uv_ray = field_uv(view_ray.xz - view_ray.y * sun_slope);
        POSITION = vec4(VERTEX.xy, 1.0, 1.0);
    #else
        POSITION = vec4(VERTEX.xy, CLIP_SPACE_FAR, 1.0);
    #endif
}

void fragment() {
    bool sky_pixel = true;
    vec4 uv;
    vec4 bank;
    float wisp;
    vec3 direction = vec3(0.0);
    #ifdef PROJECT_CLOUD_SHADOWS
        float depth = textureLod(scene_depth, SCREEN_UV, 0.0).r;
        sky_pixel = depth <= 0.0;
        if (!sky_pixel) {
            float ndc = mix(CLIP_SPACE_FAR, 1.0, depth);
            float z = (INV_PROJECTION_MATRIX[2][2] * ndc + INV_PROJECTION_MATRIX[3][2])
                / (INV_PROJECTION_MATRIX[2][3] * ndc + INV_PROJECTION_MATRIX[3][3]);
            if (ray_origin.y - view_ray.y * z >= CLOUD_HEIGHT) {
                discard;
            }
            uv = projected_uv - projected_uv_ray * z;
            // Ground receives soft transmittance. The 128² mip removes small
            // sky detail and avoids anisotropic/derivative work on silhouettes.
            bank = textureLod(noise_map, uv.xy, 2.0);
            wisp = textureLod(noise_map, uv.zw, 2.0).a;
        }
    #endif
    if (sky_pixel) {
        direction = normalize(view_ray);
        if (direction.y < 0.018 || ray_origin.y >= CLOUD_HEIGHT) {
            discard;
        }
        vec2 footprint = ray_origin.xz + view_ray.xz * ((CLOUD_HEIGHT - ray_origin.y) / view_ray.y);
        uv = field_uv(footprint) + vec4(bank_offset, wisp_offset);
        bank = texture(noise_map, uv.xy);
        wisp = texture(noise_map, uv.zw).a;
    }
    float density = 0.68 * bank.r + 0.32 * wisp;
    float mask = smoothstep(coverage - 0.055, coverage + 0.10, density);
    if (sky_pixel) {
        float thickness = smoothstep(coverage - 0.005, coverage + 0.27, density);
        float silver = exp(-6.0 * length(direction - to_light));
        float slope = dot(bank.gb - vec2(0.5), to_light.xz);
        float shade = clamp(thickness * (0.81 - 0.55 * silver) - 0.48 * slope, 0.0, 1.0);
        ALBEDO = mix(cloud_top.rgb, cloud_base.rgb, shade);
        ALPHA = opacity * mask * smoothstep(0.018, 0.12, direction.y) * (1.0 - 0.58 * silver);
    } else {
        ALBEDO = vec3(0.0);
        ALPHA = mask * shadow_strength;
    }
}
