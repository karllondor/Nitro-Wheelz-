uniform float snow_clump_scale = 1.0;
uniform float seconds = 0.0;
uniform int source_seed = 0;
uniform sampler2D powder_masks : filter_linear_mipmap, repeat_disable;
varying flat int kind;
varying flat float opacity;
varying float ground_clearance;

// 16 emission slots × 4 real wheels per bank. All three families share one draw.
void vertex() {
    int bank = INSTANCE_ID / 64;
    int wheel = INSTANCE_ID % 4;
    kind = (bank == 2) ? 2 : ((bank == 1 || bank == 3 || bank == 5) ? 1 : 0);
    vec4 data = INSTANCE_CUSTOM;
    float duration = (kind == 0) ? 1.15 : ((kind == 1) ? 0.65 : 1.48);
    float age = seconds - data.x;
    opacity = 0.0;
    ground_clearance = 0.0;
    if (age < -0.0001 || age >= duration || data.y <= 0.0) {
        // Collapse expired quads before rasterization, including distant empty pool cells.
        POSITION = vec4(2.0, 2.0, 2.0, 1.0);
    } else {
        int tick = int(floor(data.x * 10.0 + 0.5));
        int key = (tick % 16381) * 103 + bank * 53 + wheel * 79 + source_seed * 37;
        float seed_a = float(key % 167) / 166.0;
        float seed_b = float((key * 43) % 193) / 192.0;
        float t = clamp(age / duration, 0.0, 1.0);
        float dose = data.y;
        float slide = data.z;
        float speed = min(data.w, 45.0);
        float side = (wheel % 2 == 0) ? -1.0 : 1.0;
        vec3 right = MODEL_MATRIX[0].xyz;
        vec3 forward = MODEL_MATRIX[2].xyz;
        vec3 centre = MODEL_MATRIX[3].xyz;
        float wake = 1.0 - (1.0-t)*(1.0-t);
        float throw_side = side * (0.3 + 0.85 * seed_a + dose * (0.55 + abs(slide))) + slide * (1.0 + 3.1*dose);
        float back = 0.38 + 0.07*speed + 0.72*seed_b;
        vec2 size;
        if (kind == 1) {
            centre += (right * throw_side - forward * back * 0.36) * t * (0.88+0.36*seed_b);
            centre.y += 0.04 + 4.0*t*(1.0-t)*(0.22+dose*(0.45+0.43*seed_a));
            size = vec2(0.46+0.85*wake, 0.41+0.88*wake)*(0.65+0.55*dose)*snow_clump_scale*0.73;
            opacity = dose * 0.98 * (1.0-smoothstep(0.64,1.0,t));
        } else if (kind == 2) {
            centre += (right * throw_side * 0.49 - forward * back * 0.83) * wake;
            centre.y += 0.13 + (0.13+0.12*seed_b)*wake;
            size = vec2(0.78+2.90*wake, 0.43+0.92*wake)*(0.67+0.63*dose);
            opacity = dose * (0.75+0.17*seed_a) * (1.0-smoothstep(0.20,1.0,t));
        } else {
            centre += (right * throw_side * 0.95 - forward * back * 0.64) * wake;
            centre.y += 0.14 + (0.55+0.55*seed_b+dose*0.60)*wake;
            size = vec2(0.54+2.31*wake, 0.49+1.92*wake)*(0.67+0.60*dose);
            opacity = dose * (0.76+0.10*seed_b) * (1.0-smoothstep(0.24,1.0,t));
        }
        vec2 vertex = VERTEX.xy;
        float angle = (kind == 2 ? 0.10 : 0.50) * (2.0*seed_b-1.0) * (0.6+t);
        float s = sin(angle);
        float c = cos(angle);
        vec2 facing = mat2(vec2(c,s),vec2(-s,c)) * (vertex * size);
        ground_clearance = centre.y-MODEL_MATRIX[3].y + INV_VIEW_MATRIX[0].y*facing.x + INV_VIEW_MATRIX[1].y*facing.y;
        VERTEX = (VIEW_MATRIX * vec4(centre,1.0)).xyz + vec3(facing, 0.0);
        POSITION = PROJECTION_MATRIX * vec4(VERTEX,1.0);
        NORMAL = normalize((VIEW_MATRIX * vec4(0.0,0.73,0.0,0.0)).xyz + vec3(0.0,0.0,0.56));
        if (seed_a > 0.5) { UV.x = 1.0 - UV.x; }
    }
}

float spray_density(vec2 uv, int layer, float strength, float height) {
    vec3 mask = texture(powder_masks, uv).rgb;
    // Fade the camera-facing sheet into its emitting road plane before the
    // depth test slices it. No depth texture or screen-space read required.
    float contact_fade = smoothstep(-0.04,0.23,height);
    return clamp(contact_fade * strength * (layer == 0 ? mask.r : (layer == 1 ? mask.g : mask.b)),0.0,0.98);
}
