shader_type spatial;
render_mode skip_vertex_transform, cull_disabled, depth_draw_never, specular_disabled, shadows_disabled;
#include "res://assets/shaders/winter/contact_spray.gdshaderinc"

void fragment() {
    float density = spray_density(UV, kind, opacity, ground_clearance);
    if (density < 0.022) { discard; }
    // Shadow the fine, dense core softly. Directional and vehicle lights still
    // colour the drifting volume under dawn, full sun and night exposures.
    float core = smoothstep(0.22,0.75,density);
    ALBEDO = kind == 1 ? vec3(0.59,0.66,0.72) : mix(vec3(0.72,0.78,0.83),vec3(0.56,0.64,0.72),core);
    EMISSION = vec3(0.029,0.034,0.048);
    ROUGHNESS = 1.0;
    ALPHA = density;
}
