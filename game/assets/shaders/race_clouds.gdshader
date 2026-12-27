// One blended draw projects from opaque receivers and the visible sky.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
#define PROJECT_CLOUD_SHADOWS
#include "res://assets/shaders/race_cloud_field.gdshaderinc"
