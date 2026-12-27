// Nitro Wheelz terrain vegetation (MultiMesh, one mesh per species).
// COLOR = baked vertex shading x per-instance species colour (MultiMesh
// colours). UV.x marks foliage (1) vs trunk / branches (0): trunks use a
// fixed bark colour. Foliage sways a little with height.
//
// Two ways to feed the sway (issue #20):
//  * MultiMesh species (trees): unit-size mesh scaled by the instance, so the
//    lever is the mesh height (VERTEX.y) and the phase comes from the
//    instance's world position (MODEL_MATRIX);
//  * merged meshes (roadside planting, baked = 1): many plants share ONE mesh
//    whose vertices are in chunk-local METRES - VERTEX.y is then the absolute
//    terrain height (the chunk centre is at y = 0), not the height above the
//    plant's own root, and MODEL_MATRIX is the chunk centre. v0.1.33 used the
//    MultiMesh formula there: a bush on 20 m terrain slid 0.5 m, on 100 m
//    terrain 2.5 m, as a whole. The merge now bakes the lever in metres (the
//    plant's own height above its root, UV2.x) and the phase (UV2.y).
shader_type spatial;
// VISUALS 2.0: crowns are made of single-sided leaf blades, so both sides draw and
// the volume normal is never flipped; sunlight glows through the leaves.
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://assets/shaders/winter/cover.gdshaderinc"
global uniform bool nitro_surface_polish;
global uniform float nitro_scene;

uniform float sway = 1.0;
uniform float baked = 0.0;
uniform vec4 bark : source_color = vec4(0.30, 0.22, 0.16, 1.0);
varying float foliage;
varying vec3 volume_normal;
varying float hue_shift;

#include "res://assets/shaders/tree_shadow_depth.gdshaderinc"

void vertex() {
	foliage = UV.x;
	float h;
	float ph;
	if (baked > 0.5) {
		h = UV2.x;
		ph = TIME * 1.1 + UV2.y;
	} else {
		vec3 root = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
		h = max(VERTEX.y - 0.25, 0.0) * UV.x;
		ph = TIME * 1.1 + root.x * 0.045 + root.z * 0.061;
	}
	VERTEX.x += sin(ph) * sway * h * 0.025;
	VERTEX.z += cos(ph * 0.83) * sway * h * 0.02;
	volume_normal = MODELVIEW_NORMAL_MATRIX * NORMAL;
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	hue_shift = sin(wp.x * 0.73 + wp.y * 1.9) * sin(wp.z * 0.61 - wp.y * 1.3);
	if (IN_SHADOW_PASS && PROJECTION_MATRIX[3][3] == 1.0) {
		MODELVIEW_MATRIX[3].z -= tree_shadow_depth_offset(MODELVIEW_MATRIX, VERTEX);
	}
}

void fragment() {
	vec3 leaf = COLOR.rgb;
	if (nitro_surface_polish) {
		// Sunny tips lean warm, the heart of the crown cool.
		leaf *= mix(vec3(0.90, 0.97, 1.08), vec3(1.10, 1.04, 0.86), 0.5 + 0.5 * hue_shift);
		if (!winter_cover) {
			// Species colours were picked for a linear clip; keep them rich under the filmic curve.
			leaf *= mix(1.0, 0.60, nitro_scene);
			BACKLIGHT = leaf * 0.05 * foliage;
		}
	}
	if (nitro_surface_polish) {
		// The underside of a branch only sees the ground.
		vec3 facet = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
		facet *= sign(dot(facet, VIEW) + 0.0001);
		float below = smoothstep(0.10, -0.45, (INV_VIEW_MATRIX * vec4(facet, 0.0)).y);
		leaf *= mix(1.0, 0.34, below);
		BACKLIGHT *= 1.0 - below;
	}
	// Leaves scatter: lean the volume normal a little toward the sky, so the side away
	// from the sun reads as dark green, not as a black cut-out.
	vec3 sky_up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	NORMAL = normalize(normalize(volume_normal) + sky_up * 0.45 * foliage);
	ALBEDO = mix(bark.rgb, leaf, foliage);
	ROUGHNESS = 0.9;
	// A leaf keeps its volume normal, which may point away from the eye: no Fresnel sheen.
	SPECULAR = nitro_surface_polish ? 0.2 * (1.0 - foliage) : 0.2;
	if (winter_cover) {
		vec3 pos = (INV_VIEW_MATRIX * vec4(VERTEX,1.0)).xyz;
		float up = normalize((INV_VIEW_MATRIX * vec4(NORMAL,0.0)).xyz).y;
		ALBEDO = accumulated_snow(ALBEDO,pos,up,mix(0.16,0.90,foliage));
	}
}
