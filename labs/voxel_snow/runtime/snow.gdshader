shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
varying vec3 world;
void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
    float compact = 1.0 - smoothstep(0.055, 0.135, world.y);
    float grain = fract(sin(dot(floor(world.xz * 105.0), vec2(13.17, 41.71))) * 4375.58);
    float detail = (grain - 0.5) * (1.0 - smoothstep(0.0015, 0.02, length(fwidth(world.xz))));
    ALBEDO = mix(vec3(0.83, 0.91, 0.97), vec3(0.35, 0.49, 0.60), compact) + detail * 0.055;
    ROUGHNESS = mix(0.93, 0.62, compact);
    SPECULAR = 0.25;
}
