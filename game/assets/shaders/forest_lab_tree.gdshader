// Nitro Wheelz FOREST LAB tree (issue #54): ONE opaque material for every species / LOD / season.
// COLOR = the baked absolute palette (vertex colours, linear) x the per-instance tint of the MultiMesh (near white,
// +-8 % so a stand of one species does not look cloned). UV.x marks foliage (1) vs wood (0): only foliage sways,
// by the same DEVELOPER > VEGETATION WIND factor as the CLASSIC trees (uniform `sway`, 1 = the build's default).
// The meshes are in METRES (a tree is ~10 units tall) and the instance scale is ~1, so the lever is the height above
// the root. No alpha, no textures, no per-fragment tricks: GL Compatibility / mobile safe.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://assets/shaders/winter/cover.gdshaderinc"

uniform float sway = 1.0;

#include "res://assets/shaders/tree_shadow_depth.gdshaderinc"

void vertex() {
	vec3 root = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float h = max(VERTEX.y - 0.6, 0.0) * UV.x;
	float ph = TIME * 1.1 + root.x * 0.045 + root.z * 0.061;
	VERTEX.x += sin(ph) * sway * h * 0.0042;
	VERTEX.z += cos(ph * 0.83) * sway * h * 0.0034;
	if (IN_SHADOW_PASS && PROJECTION_MATRIX[3][3] == 1.0) {
		MODELVIEW_MATRIX[3].z -= tree_shadow_depth_offset(MODELVIEW_MATRIX, VERTEX);
	}
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.92;
	SPECULAR = 0.15;
	if (winter_cover) {
		vec3 pos = (INV_VIEW_MATRIX * vec4(VERTEX,1.0)).xyz;
		float up = normalize((INV_VIEW_MATRIX * vec4(NORMAL,0.0)).xyz).y;
		ALBEDO = accumulated_snow(ALBEDO,pos,up,mix(0.16,0.90,UV.x));
	}
}
