// The Compatibility directional shadow camera is orthographic with a zero
// near plane. Uphill casters behind that plane still project onto the road.
// Move only their light-space Z to just inside the map, keeping XY and the
// original cascade depth precision. Positional lights use perspective.
float tree_shadow_depth_offset(mat4 modelview, vec3 vertex) {
	return max((modelview * vec4(vertex, 1.0)).z + 0.001, 0.0);
}
