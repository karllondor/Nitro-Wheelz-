#ifdef PROJECT_CLOUD_SHADOWS
uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;
#endif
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

float field(vec2 metres) {
    // Independent winds in metres/second. Turn and stretch the second bank,
    // then erode both with a third drifting layer. Even at a full macro-tile
    // offset the warp, second bank and edge detail land in different places.
    vec2 p = metres + seed_offset;
    vec2 drift = p - vec2(5.4, 1.9) * phase_seconds;
    float warp = texture(noise_map, drift / 2237.0 + 0.37).r - 0.45;
    vec2 bank = drift / 940.0 + vec2(warp * 0.49, warp * -0.33);
    vec2 upper = (p - vec2(2.2, -2.8) * phase_seconds) / 457.0;
    upper = vec2(dot(upper, vec2(0.68, 0.73)), dot(upper, vec2(-0.73, 0.68)) * 1.75);
    float broad = texture(noise_map, bank).r;
    float wisps = texture(noise_map, upper + vec2(0.21, warp * 0.54)).r;
    float edge = texture(noise_map, bank * 4.173 + vec2(0.74, -0.53) + wisps * 0.16).r;
    return 0.54 * broad + 0.31 * wisps + 0.15 * edge;
}

// Inverse projection at the screen corners. Perspective rays and orthographic
// origins interpolate linearly across the viewport, including off-centre lenses.
varying vec3 view_ray;
varying vec3 ray_origin;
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
    #ifdef PROJECT_CLOUD_SHADOWS
        POSITION = vec4(VERTEX.xy, 1.0, 1.0);
    #else
        POSITION = vec4(VERTEX.xy, CLIP_SPACE_FAR, 1.0);
    #endif
}

void fragment() {
    vec3 direction = normalize(view_ray);
    vec3 origin = ray_origin;
    bool sky_pixel = true;
    #ifdef PROJECT_CLOUD_SHADOWS
        float depth = textureLod(scene_depth, SCREEN_UV, 0.0).r;
        sky_pixel = depth <= 0.0;
        if (!sky_pixel) {
            // Only Z/W depend on sampled depth. XY and rotated world direction
            // were already reconstructed in the vertex stage.
            float ndc = mix(CLIP_SPACE_FAR, 1.0, depth);
            float view_z = (INV_PROJECTION_MATRIX[2][2] * ndc + INV_PROJECTION_MATRIX[3][2])
                / (INV_PROJECTION_MATRIX[2][3] * ndc + INV_PROJECTION_MATRIX[3][3]);
            origin -= view_ray * view_z;
            direction = to_light;
        }
    #endif
    float distance_up = CLOUD_HEIGHT - origin.y;
    if (direction.y < 0.018 || distance_up <= 0.0 || (!sky_pixel && shadow_strength == 0.0)) {
        discard;
    }
    vec2 footprint = origin.xz + direction.xz * (distance_up / direction.y);
    float density = field(footprint);
    float mask = smoothstep(coverage - 0.055, coverage + 0.10, density);
    if (sky_pixel) {
        float depth_in_cloud = smoothstep(coverage + 0.055, coverage + 0.30, density);
        float silver = exp(-6.0 * length(direction - to_light));
        ALBEDO = mix(cloud_top.rgb, cloud_base.rgb, depth_in_cloud * (1.0 - 0.7 * silver));
        ALPHA = opacity * mask * smoothstep(0.018, 0.12, direction.y) * (1.0 - 0.58 * silver);
    } else {
        ALBEDO = vec3(0.0);
        ALPHA = mask * shadow_strength;
    }
}
