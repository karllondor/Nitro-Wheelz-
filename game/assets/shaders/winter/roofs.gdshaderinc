uniform int roof_count = 0;
uniform vec4 roof_bounds[8]; // min XZ, max XZ
uniform float roof_y[8];

float winter_exposure(vec3 p) {
    float exposed = 1.0;
    for (int i = 0; i < roof_count; i++) {
        vec4 b = roof_bounds[i];
        vec2 edge = max(b.xy-p.xz,p.xz-b.zw);
        if (p.y < roof_y[i]) {
            exposed = min(exposed, smoothstep(-0.35,0.85,max(edge.x,edge.y)));
        }
    }
    return exposed;
}
