shader_type spatial;
render_mode cull_disabled, depth_draw_never, specular_disabled;
uniform float seconds;
varying float opacity;
void vertex() {
    vec4 data = INSTANCE_CUSTOM;
    float life = mod(seconds-data.x+8.0,8.0)/0.86;
    float t = clamp(life,0.0,1.0);
    vec3 start = MODEL_MATRIX[3].xyz;
    vec3 spread = MODEL_MATRIX[0].xyz*data.z + MODEL_MATRIX[2].xyz*(0.75+data.w);
    vec3 at = start + spread*t*data.y*2.8;
    at.y += (1.4*t-0.48*t*t)*data.y;
    vec4 centre = VIEW_MATRIX*vec4(at,1.0);
    centre.xy += VERTEX.xy*(0.23+1.6*t)*(0.4+data.y);
    POSITION = PROJECTION_MATRIX*centre;
    VERTEX = (inverse(MODEL_MATRIX)*INV_VIEW_MATRIX*centre).xyz;
    opacity = step(0.0,life)*(1.0-t)*(1.0-t)*data.y;
}
void fragment() {
    vec2 uv = UV*2.0-1.0;
    float dust = max(0.0,1.0-dot(uv,uv));
    ALBEDO = vec3(0.80,0.87,0.94);
    ALPHA = opacity*dust*dust*0.80;
}
