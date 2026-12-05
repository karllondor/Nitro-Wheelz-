// At night, early depth rejection skips opaque pixels and no depth copy is required.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
#include "res://assets/shaders/race_cloud_field.gdshaderinc"
