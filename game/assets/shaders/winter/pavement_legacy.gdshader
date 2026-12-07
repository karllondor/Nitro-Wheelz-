shader_type spatial;
render_mode cull_disabled;
#include "res://assets/shaders/winter/roofs.gdshaderinc"
uniform sampler2D pavement : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D snow_detail : filter_linear_mipmap, repeat_enable;
uniform bool pad = false;
varying vec3 wp;
varying float across;

void vertex() {
    wp = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
    across = UV2.x;
}
void fragment() {
    // Surface.weights, revision 1. Paint, signs and kerbs are separate meshes.
    float lane = pad ? sin(wp.x*0.051+0.8*sin(wp.z*0.035)) : across;
    float bank = smoothstep(0.64,0.95,abs(lane)+0.09*sin(wp.z*0.063+wp.x*0.049));
    float rut = 1.0-smoothstep(0.035,0.18,abs(abs(lane)-0.36));
    float wind = sin(wp.x*0.058+wp.z*0.032)+0.48*sin(wp.z*0.094-wp.x*0.024);
    float ice = (1.0-bank)*smoothstep(0.84,1.26,wind)*(0.45+0.55*rut);
    float bare = rut*(1.0-bank)*(1.0-ice)*smoothstep(-0.68,0.05,-wind);
    float cover = winter_exposure(wp);
    float grain = texture(pavement,UV).g;
    float fleck = texture(snow_detail,wp.xz/5.2).r;
    float sweep = texture(snow_detail,vec2(wp.x+wp.z*0.22,wp.z*0.37)/23.0).r;
    vec3 dry = texture(pavement,UV).rgb * COLOR.rgb;
    dry = mix(dry,vec3(0.34,0.37,0.40),0.26+0.42*sweep);
    vec3 pack = vec3(0.42,0.46,0.52)*(0.61+0.30*grain+0.23*fleck+0.20*sweep);
    vec3 fresh = vec3(0.69,0.72,0.77)*(0.85+0.12*sweep+0.08*fleck);
    vec3 glaze = vec3(0.22,0.29,0.37)*(0.79+0.20*sweep+0.15*grain);
    ALBEDO = mix(texture(pavement,UV).rgb*COLOR.rgb, dry*bare+pack*(1.0-bare-bank-ice)+fresh*bank+glaze*ice,cover);
    ROUGHNESS = mix(0.91,0.24,ice*cover);
    SPECULAR = 0.14+0.24*ice*cover;
}
