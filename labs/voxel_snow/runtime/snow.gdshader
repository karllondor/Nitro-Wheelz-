shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
varying vec3 world;
void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

float hash(vec2 p) { return fract(sin(dot(p, vec2(13.17, 41.71))) * 4375.58); }
float noise_at(vec2 p) {
    vec2 i = floor(p);
    vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
    return mix(mix(hash(i), hash(i + vec2(1,0)), f.x),
               mix(hash(i + vec2(0,1)), hash(i + vec2(1,1)), f.x), f.y);
}
void fragment() {
    float compact = 1.0 - smoothstep(0.052, 0.145, world.y);
    float drift = noise_at(world.xz * vec2(1.3, 3.1)) - 0.5;
    float ripple = sin(world.z * 11.0 + world.x * 3.4 + drift * 5.0);
    float grain = (hash(floor(world.xz * 96.0)) - 0.5) *
            (1.0 - smoothstep(0.003, 0.023, length(fwidth(world.xz))));
    ALBEDO = mix(vec3(0.56, 0.63, 0.69), vec3(0.24, 0.34, 0.41), compact)
            + drift * 0.045 + ripple * 0.009 + grain * 0.055;
    ROUGHNESS = mix(0.94, 0.67, compact);
    SPECULAR = 0.17;
}
