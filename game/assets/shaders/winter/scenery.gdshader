shader_type spatial;
render_mode cull_disabled;
#include "res://assets/shaders/winter/cover.gdshaderinc"
#include "res://assets/shaders/winter/roofs.gdshaderinc"
uniform float winter_trim = 0.0;
uniform vec4 base : source_color = vec4(1.0);
uniform sampler2D detail : source_color, hint_default_white, filter_linear_mipmap, repeat_enable;
uniform bool use_color = true;
uniform vec2 uv_scale = vec2(1.0);
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; }
void fragment() {
    vec3 color = base.rgb*texture(detail,UV*uv_scale).rgb*(use_color ? COLOR.rgb : vec3(1.0));
    vec3 n = normalize((INV_VIEW_MATRIX*vec4(NORMAL,0.0)).xyz);
    // Some legacy merged boxes use an UP lighting normal on every face.
    vec3 face = cross(dFdx(wp), dFdy(wp));
    float up = min(n.y,abs(face.y)/max(length(face),0.00001));
    if (winter_trim > 0.0) {
        float top = smoothstep(0.70,0.94,up);
        ALBEDO = mix(color, vec3(0.775, 0.781, 0.792), top * winter_trim * winter_exposure(wp));
    } else {
        ALBEDO = accumulated_snow(color,wp,up,0.88);
    }
    ROUGHNESS = 0.88;
}
