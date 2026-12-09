shader_type spatial;
render_mode cull_disabled, shadows_disabled, depth_draw_never, specular_disabled;
#include "res://assets/shaders/winter/roofs.gdshaderinc"
uniform float seconds;
uniform float snow_intensity = 1.0;
uniform vec3 focus;
varying float opacity;
void vertex() {
    vec4 seed = INSTANCE_CUSTOM;
    vec3 box = vec3(72.0,22.0,72.0);
    float t = seconds*(0.8+seed.w*0.40);
    vec3 motion = vec3(0.75*t + sin(t*0.8+seed.x*18.0)*0.52,
                       -t*(1.2+seed.w),0.38*t+sin(t+seed.y*31.0)*0.25);
    vec3 local = mod(seed.xyz*box+motion-focus,box)-box*0.5;
    vec3 pos = focus + local;
    opacity = winter_exposure(pos)*smoothstep(0.0,2.0,11.0-abs(local.y));
    // Each instance is one lit camera-facing flake. Position is anchored in
    // world space, even during chase/top-down switches and replay seeks.
    vec4 centre = VIEW_MATRIX * vec4(pos,1.0);
    float radius = 0.037+0.087*seed.w;
    centre.xy += VERTEX.xy*radius;
    POSITION = PROJECTION_MATRIX*centre;
    VERTEX = (INV_VIEW_MATRIX*centre).xyz-MODEL_MATRIX[3].xyz;
    NORMAL = INV_VIEW_MATRIX[2].xyz;
}
void fragment() {
    vec2 uv = UV*2.0-1.0;
    float shape = max(0.0,1.0-dot(uv,uv));
    ALBEDO = vec3(0.80,0.89,0.98);
    EMISSION = vec3(0.11,0.15,0.20);
    ALPHA = opacity * shape * 0.82 * snow_intensity;
    ROUGHNESS = 1.0;
}
