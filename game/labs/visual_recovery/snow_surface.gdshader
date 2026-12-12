shader_type spatial;
render_mode cull_disabled, diffuse_burley;

// Deliberately reuse QA70's persistent map, 4 cm optical profile and shading.
// The only A/B variable is actual vertex height; this is a flat-surface LAB.
#include "res://assets/shaders/winter/snow_pages.gdshaderinc"

uniform bool geometry_on = false;
// Raw linear values match QA70's DAY snow; no unrelated colour-space change.
uniform vec3 fresh_colour = vec3(0.74, 0.76, 0.80);
uniform vec3 asphalt_colour = vec3(0.18, 0.19, 0.21);
varying vec3 road_position;

void vertex() {
    road_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    if (geometry_on) {
        // The undeformed blanket is above the road. A fully cleared channel
        // reaches the road datum; displaced banks rise above that blanket.
        // This fixture has an identity basis and a flat horizontal substrate.
        vec3 state = snow_field(road_position);
        VERTEX.y += snow_visual_depth + snow_relief(state);
    }
}

void fragment() {
    vec3 state = snow_field(road_position);
    ALBEDO = snow_tint(fresh_colour, asphalt_colour, state);
    NORMAL = snow_normal(road_position, NORMAL, mat3(VIEW_MATRIX), snow_relief(state));
    ROUGHNESS = 0.99;
    SPECULAR = 0.065;
}
