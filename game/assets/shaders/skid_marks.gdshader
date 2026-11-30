// Tyre marks: restore the broad v0.1.35 look at 90% of its original opacity.
// Keep the central 70% of the width solid and feather only the outer edges.
// Vertex alpha retains the per-chunk age fade; UV.x runs across the mark (0..1).
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.02, 0.02, 0.03, 1.0);
uniform float strength : hint_range(0.0, 1.0) = 0.45;
uniform float core : hint_range(0.0, 0.9) = 0.70;

uniform float age_opacity : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	float edge = abs(UV.x * 2.0 - 1.0);              // 0 in the middle .. 1 at the side
	float a = 1.0 - smoothstep(core, 1.0, edge);
	ALBEDO = tint.rgb;
	ALPHA = a * strength * COLOR.a * age_opacity;
}
