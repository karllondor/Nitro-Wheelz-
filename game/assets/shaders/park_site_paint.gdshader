shader_type spatial;
render_mode unshaded, cull_disabled;
// Park road paint (park_site_mesh.gd). Unshaded vertex colour, like the plain
// material it replaces, with one addition: a thin line never gets narrower than
// `min_pixels` on screen. Without antialiasing a 0.2-0.3 m line is sub-pixel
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
		float metres_per_pixel = 2.0 * depth / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
		float extra = clamp(0.5 * min_pixels * metres_per_pixel - assumed_half_width, 0.0, max_extra);
		VERTEX += normalize(across) * extra;
	}
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	ALBEDO = COLOR.rgb;
}
