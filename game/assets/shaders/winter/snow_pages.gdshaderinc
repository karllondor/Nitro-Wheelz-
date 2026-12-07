// Raw linear data; the CPU atlas supplies only the visible 16 m pages.
uniform bool snow_has_tracks = false;
uniform highp sampler2DArray snow_tiles : filter_linear, repeat_disable;
uniform highp sampler2D snow_page_index : filter_nearest, repeat_disable;
uniform ivec2 snow_page_origin;
uniform float snow_page_heights[64];
const float SNOW_LAYER_HEIGHT = 2.0;

vec3 snow_deformation(vec3 p) {
    if (!snow_has_tracks) { return vec3(0.0); }
    vec2 tile_pos = p.xz * (1.0 / 16.0);
    ivec2 column = ivec2(floor(tile_pos)) - snow_page_origin;
    if (any(lessThan(column, ivec2(0))) || any(greaterThanEqual(column, ivec2(17)))) {
        return vec3(0.0);
    }
    ivec4 ids = ivec4(texelFetch(snow_page_index, column, 0) * 255.0 + 0.5);
    vec2 local = fract(tile_pos);
    vec3 best = vec3(0.0);
    float best_distance = 0.65;
    for (int i = 0; i < 4; i++) {
        int page = ids[i] - 1;
        if (page < 0) { break; }
        float base = snow_page_heights[page];
        if (p.y < base - 0.65 || p.y > base + SNOW_LAYER_HEIGHT + 0.65) { continue; }
        vec4 stamp = textureLod(snow_tiles, vec3(local, float(page)), 0.0);
        if (max(max(stamp.r,stamp.g),stamp.b) < 0.001) { continue; }
        // Keep height independent from bilinear interpolation into empty
        // cells. Empty edge texels only borrow the footprint in their slab.
        float a = texelFetch(snow_tiles, ivec3(ivec2(local * 128.0), page), 0).a;
        float y = base + (a * 255.0 - 1.0) * (SNOW_LAYER_HEIGHT / 254.0);
        float distance_y = a > 0.0 ? abs(y - p.y) : 0.649;
        if (distance_y < best_distance && (a > 0.0 || (p.y >= base && p.y < base + SNOW_LAYER_HEIGHT))) {
            best_distance = distance_y;
            best = stamp.rgb;
        }
    }
    return best;
}

float snow_relief(vec3 state) {
    return -0.055 * state.r + 0.064 * state.b;
}

vec3 snow_tint(vec3 fresh, vec3 ground, vec3 state) {
    float density = smoothstep(0.015, 0.8, state.g);
    float cleared = smoothstep(0.55, 0.99, state.r);
    vec3 pressed = fresh * vec3(0.64, 0.69, 0.74);
    vec3 snow = mix(fresh, pressed, density);
    snow = mix(snow, ground, cleared);
    return mix(snow, fresh * 1.055, smoothstep(0.015, 0.65, state.b));
}

vec3 snow_normal(vec3 position, vec3 normal, mat3 view_basis, float height_m) {
    // Reconstruct the slope of the centimetre-scale snow layer from the
    // same continuous filtered height used for colour. No tangent stream
    // or subdivided road mesh is required.
    vec2 dx = dFdx(position.xz), dy = dFdy(position.xz);
    float determinant = dx.x*dy.y - dx.y*dy.x;
    float inverse_det = sign(determinant) / max(abs(determinant), 0.000001);
    float hx = dFdx(height_m), hy = dFdy(height_m);
    vec2 gradient = vec2(hx*dy.y - hy*dx.y, dx.x*hy - dy.x*hx) * inverse_det;
    gradient = clamp(gradient, vec2(-0.85), vec2(0.85));
    return normalize(normal + view_basis * vec3(-gradient.x, 0.0, -gradient.y));
}
