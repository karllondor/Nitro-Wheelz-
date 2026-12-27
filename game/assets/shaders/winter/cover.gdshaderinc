// Local to winter material instances. Materials shared by garages and other
// viewports retain the original shading and wind.
uniform bool winter_cover = false;
uniform sampler2D snow_detail : filter_linear_mipmap, repeat_enable;

vec3 accumulated_snow(vec3 base, vec3 pos, float up, float strength) {
    float drift = texture(snow_detail,(pos.xz+pos.y*vec2(0.31,0.23))/58.0).r;
    float height = clamp(pos.y * 0.0016, -0.08, 0.16);
    float mask = smoothstep(0.17,0.93, up + height + (drift-0.5)*0.45);
    vec3 snow = mix(vec3(0.51,0.57,0.65),vec3(0.76,0.80,0.84),drift);
    return mix(base,snow*(0.76+0.24*clamp(dot(base,vec3(0.27,0.53,0.20)),0.0,1.0)),mask*strength);
}
