shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

uniform float floor_center = 0.72;

void fragment() {
	vec2 mirrored_uv = vec2(UV.x, 1.0 - UV.y);
	float depth = smoothstep(floor_center - 0.08, floor_center + 0.27, UV.y);
	mirrored_uv.x += sin(UV.y * 340.0) * 0.0015 * depth;
	vec2 blur = TEXTURE_PIXEL_SIZE * mix(0.65, 2.7, depth);
	vec4 reflection = texture(TEXTURE, mirrored_uv) * 0.40;
	reflection += texture(TEXTURE, mirrored_uv + vec2(blur.x, 0.0)) * 0.15;
	reflection += texture(TEXTURE, mirrored_uv - vec2(blur.x, 0.0)) * 0.15;
	reflection += texture(TEXTURE, mirrored_uv + vec2(0.0, blur.y)) * 0.15;
	reflection += texture(TEXTURE, mirrored_uv - vec2(0.0, blur.y)) * 0.15;
	float opacity = 0.53 * (1.0 - depth * 0.86);
	COLOR = vec4(reflection.rgb * vec3(0.85, 0.75, 0.97), reflection.a) * opacity;
}
