shader_type spatial;
render_mode cull_disabled, diffuse_burley;
#include "res://assets/shaders/winter/roofs.gdshaderinc"
#include "res://assets/shaders/winter/snow_pages.gdshaderinc"

uniform sampler2D pavement : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D snow_detail : filter_linear_mipmap, repeat_enable;
uniform float shoulder = 0.0;
uniform float snow_value = 1.0;
uniform bool world_uv = false;
uniform bool textured_substrate = true;
uniform vec4 substrate : source_color = vec4(1.0);
uniform bool snow_grid_patch = false;
uniform vec4 snow_window;
uniform vec2 snow_mesh_focus;
varying float mesh_height;
varying vec3 wp;
varying float up;
varying vec3 ground_normal;

void vertex() {
    wp = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
    ground_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
    mesh_height=0.0;
    if (snow_grid_patch) {
        float fade=1.0-smoothstep(2.6,4.0,length(wp.xz-snow_mesh_focus));
        mesh_height=fade*winter_exposure(wp)*snow_relief(snow_field(wp,1.0));
        VERTEX.y+=mesh_height;
    }
    up = ground_normal.y;
}

void fragment() {
    // Only patches replace original road triangles inside the local window.
    if (!snow_grid_patch && all(greaterThanEqual(wp.xz,snow_window.xy)) && all(lessThan(wp.xz,snow_window.zw))) {
        discard;
    }
    vec3 eye = INV_VIEW_MATRIX[3].xyz;
    float near_weight = 1.0 - smoothstep(snow_detail_range*0.60,snow_detail_range,length(eye-wp));
    float detail = snow_experiment == 2 ? near_weight : 1.0;
    float cover = winter_exposure(wp) * smoothstep(0.15,0.68,up);
    vec3 state = snow_field(wp,detail);
    vec3 hit = wp+vec3(0.0,mesh_height,0.0);
    vec2 uv = world_uv ? wp.xz * 0.05556 : UV;
    vec3 dry = substrate.rgb * COLOR.rgb;
    // Crossover decks and Park ramps are vertex-coloured geometry without UVs.
    if (textured_substrate) {
        dry *= texture(pavement, uv).rgb;
    }
    // Broad gentle variation and small wind ripples, without painted wheel
    // lanes. The underlying pavement texture only returns as snow is removed.
    float drift = texture(snow_detail, (wp.xz + wp.zx * vec2(0.12, 0.23)) / 18.0).r;
    float grain = texture(snow_detail, wp.xz / 0.83).r;
    float medium = texture(snow_detail, wp.xz / vec2(3.9, 2.6)).r;
    vec3 fresh = mix(vec3(0.543,0.550,0.548), vec3(0.626,0.637,0.629), drift);
    fresh *= snow_value * (0.946 + 0.052 * medium + 0.039 * grain);
    fresh = mix(fresh, fresh * vec3(0.89,0.92,0.94), shoulder);

    ALBEDO = mix(dry, snow_tint(fresh, dry, state), cover);
    float relief = (snow_relief(state) + 0.0016*medium + 0.0007*grain) * cover;
    NORMAL = snow_normal(hit, NORMAL, mat3(VIEW_MATRIX), relief);
    ROUGHNESS = mix(0.90, 0.99, cover);
    SPECULAR = mix(0.12, 0.065, cover);
}
