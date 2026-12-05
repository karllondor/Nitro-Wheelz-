shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 halo_color : source_color = vec4(1.0, 0.21, 0.28, 1.0);
uniform float strength = 0.0;
varying float rear_visibility;

void vertex() {
    vec3 center = MODELVIEW_MATRIX[3].xyz;
    vec3 toward_camera = PROJECTION_MATRIX[3][3] > 0.5 ? vec3(0.0, 0.0, 1.0) : normalize(-center);
    rear_visibility = smoothstep(0.08, 0.62, dot(normalize(MODELVIEW_MATRIX[2].xyz), toward_camera));

    // Turn only the halo toward the camera. The lens stays on the car.
    vec2 scale = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
    MODELVIEW_MATRIX = mat4(vec4(scale.x, 0.0, 0.0, 0.0), vec4(0.0, scale.y, 0.0, 0.0),
        vec4(0.0, 0.0, 1.0, 0.0), vec4(center, 1.0));
}

void fragment() {
    float falloff = 1.0 - smoothstep(0.0, 1.0, length(UV * 2.0 - 1.0));
    ALBEDO = halo_color.rgb;
    ALPHA = strength * rear_visibility * falloff * falloff;
}
