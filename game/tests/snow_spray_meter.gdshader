shader_type spatial;
render_mode skip_vertex_transform, cull_disabled, unshaded, blend_add, depth_draw_never, fog_disabled;
#include "res://assets/shaders/winter/contact_spray.gdshaderinc"
uniform bool count_empty_borders = false;

void fragment() {
    if (!count_empty_borders && spray_density(UV,kind,opacity,ground_clearance) < 0.022) { discard; }
    ALBEDO = vec3(1.0/32.0);
    ALPHA = 1.0;
}
