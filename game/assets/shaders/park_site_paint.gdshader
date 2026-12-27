shader_type spatial;
render_mode cull_disabled;
// Preserve the lit response of Park paint in the integrated race environment.
// Thin strips widen toward the target screen width, subject to a bounded
// expansion. Without antialiasing a 0.2-0.3 m line is sub-pixel
// beyond ~100 m and breaks into dots that crawl while driving. Strip vertices
// carry the unit direction across the line in NORMAL.xz (outward from the line
// centre); all other paint keeps NORMAL = UP and is not touched.
uniform float min_pixels = 1.7;
uniform float assumed_half_width = 0.13;
uniform float max_extra = 1.6;

void vertex() {
	vec3 across = vec3(NORMAL.x, 0.0, NORMAL.z);
	if (dot(across, across) > 0.25) {
		float depth = max(-(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z, 0.0);
		// The top-down camera is orthographic: unlike perspective, its
		// pixel footprint does not grow with view-space distance.
		float perspective_depth = abs(PROJECTION_MATRIX[3][3]) > 0.5 ? 1.0 : depth;
		float metres_per_pixel = 2.0 * perspective_depth / max(abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y, 0.00001);
		float extra = clamp(0.5 * min_pixels * metres_per_pixel - assumed_half_width, 0.0, max_extra);
		VERTEX += normalize(across) * extra;
	}
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.92;
	SPECULAR = 0.12;
}
