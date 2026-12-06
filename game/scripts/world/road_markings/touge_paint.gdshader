shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_back;

uniform sampler2D warning_mask : filter_linear_mipmap_anisotropic, repeat_disable;

void vertex() {
    POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
    // Godot's reversed Z uses greater depth for nearer surfaces. Keep the
    // paint on the asphalt in world space and bias it only in the depth buffer.
    POSITION.z += POSITION.w * 0.000001;
}

void fragment() {
    if (UV.x >= 0.0 && texture(warning_mask, UV).r < 0.47) {
        discard;
    }
    ALBEDO = COLOR.rgb;
}
