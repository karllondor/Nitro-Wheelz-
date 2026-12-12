// OPTIONAL VISUAL LAB: environment-lit alternative to nitro_car_body.gdshader.
// Same A86 body mesh, albedo, paint/detail/lamp masks and lamp controls.
// The production shader remains unchanged. This candidate requires an actual
// lit environment/sky to show reflected surroundings; it creates no synthetic
// camera-space softboxes, horizon reflection, rim light or painted body shading.
// Uses the ordinary spatial material outputs in GL Compatibility. No clearcoat,
// custom light(), screen-space reflection, or RenderingDevice-only feature.
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;

uniform float variant_slot = 0.0;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D mask_tex : hint_default_black, filter_linear_mipmap, repeat_disable;
uniform sampler2D mask_tag_tex : hint_default_black, filter_nearest, repeat_disable;

uniform vec4 paint : source_color = vec4(0.93, 0.93, 0.92, 1.0);
uniform float roughness : hint_range(0.0, 1.0) = 0.20;
uniform float metallic : hint_range(0.0, 1.0) = 0.0;
// Legacy studio controls stay addressable for material/cosmetic interface
// compatibility. They intentionally do not inject illumination in this lab.
uniform float gloss : hint_range(0.0, 3.0) = 1.0;
uniform float rim : hint_range(0.0, 3.0) = 0.6;
uniform float glow : hint_range(0.0, 8.0) = 0.0;
uniform vec4 studio : source_color = vec4(0.97, 0.97, 1.0, 1.0);
// Still used by the original daylight brake-lens treatment and explicit glow.
uniform float road_reflection = 1.0;
uniform vec4 floor_tint : source_color = vec4(0.11, 0.11, 0.13, 1.0);
uniform float body_shade : hint_range(0.0, 1.0) = 0.27;
uniform vec4 shade_tint : source_color = vec4(1.0, 0.94, 0.84, 1.0);
uniform float depth : hint_range(0.0, 1.0) = 0.24;
uniform float coat : hint_range(0.5, 3.0) = 1.4;
uniform float horizon : hint_range(0.0, 2.0) = 1.0;
uniform float horizon_sharp : hint_range(0.01, 0.5) = 0.07;
// The source textured-body shader has no livery support; preserve its interface.
uniform sampler2D livery_tex : source_color, hint_default_transparent, filter_linear_mipmap, repeat_disable;
uniform float livery_on : hint_range(0.0, 1.0) = 0.0;
uniform float trim_roughness : hint_range(0.0, 1.0) = 0.45;
// Legacy synthetic trim reflection strength, accepted but unused in this lab.
uniform float trim_gloss : hint_range(0.0, 2.0) = 0.55;
uniform vec2 detail_range = vec2(0.30, 1.12);
uniform vec2 detail_keep = vec2(0.62, 0.90);

// Lamp interface and classification remain the production shader's behavior.
uniform bool lamp_tags = true;
uniform vec3 lamp_main_rgb : source_color = vec3(1.0, 0.91, 0.74);
uniform vec3 lamp_fog_rgb : source_color = vec3(1.0, 0.78, 0.12);
uniform vec3 lamp_tail_rgb : source_color = vec3(0.85, 0.022, 0.032);
uniform vec3 lamp_indicator_rgb : source_color = vec3(1.0, 0.46, 0.04);
uniform vec3 lamp_reverse_rgb : source_color = vec3(0.95, 0.95, 0.92);
uniform vec4 lamp_tag_levels = vec4(0.0);
uniform float lamp_reverse_level = 0.0;

void fragment() {
	vec3 tex = texture(albedo_tex, UV).rgb;
	vec4 mk = texture(mask_tex, UV);
	float pm = clamp(mk.r, 0.0, 1.0);
	float detail = clamp(mk.g * 2.0, detail_range.x, detail_range.y);
	// Preserve the source cleanup: baked mild reflections flatten, deep panel
	// gaps/vents/seams remain. This does not alter geometry or repair its normals.
	detail = mix(detail, 1.0, smoothstep(detail_keep.x, detail_keep.y, detail));
	ALBEDO = mix(tex, paint.rgb * detail, pm);
	// The renderer performs its own energy accounting. Do not darken ALBEDO a
	// second time to compensate for metallic reflection as the studio shader did.
	METALLIC = clamp(metallic * 0.6, 0.0, 1.0) * pm;
	SPECULAR = 0.5;
	// Conservative lab floors keep paint glossy without mirror-sharp aliasing,
	// and separate rubber/trim from bodywork. Existing finish roughness still
	// distinguishes solid, metallic and pearl. No extra texture is introduced.
	float paint_roughness = clamp(roughness, 0.16, 1.0);
	float part_roughness = clamp(trim_roughness, 0.52, 1.0);
	vec3 lamp = vec3(0.0);
	float daylight_lens = 0.0;
	if (lamp_tags) {
		float t = floor(texture(mask_tag_tex, UV).b * 255.0 / 40.0 + 0.5);
		// The lit part of a lamp follows its lens in the texture.
		float lens = smoothstep(0.08, 0.55, dot(tex, vec3(0.2126, 0.7152, 0.0722)));
		if (t > 0.5 && t < 5.5) {
			part_roughness = mix(part_roughness, 0.22, lens);
		}
		if (t > 0.5 && t < 1.5) { lamp = lamp_main_rgb * lamp_tag_levels.x * 3.2 * lens; }
		else if (t < 2.5 && t > 1.5) { lamp = lamp_fog_rgb * lamp_tag_levels.y * 2.4 * lens; }
		else if (t < 3.5 && t > 2.5) {
			float red = smoothstep(0.02, 0.25, tex.r - max(tex.g, tex.b));
			lamp = lamp_tail_rgb * lamp_tag_levels.z * (0.35 + red);
			if (road_reflection >= 0.99) {
				daylight_lens = 1.0;
				lamp = mix(lamp, lamp_tail_rgb * 2.8 * (0.35 + red), smoothstep(0.52, 1.0, lamp_tag_levels.z));
			}
		}
		else if (t < 4.5 && t > 3.5) { lamp = lamp_indicator_rgb * lamp_tag_levels.w * 2.0 * lens; }
		else if (t > 4.5) { lamp = lamp_reverse_rgb * lamp_reverse_level * 2.2 * lens; }
	}
	ROUGHNESS = mix(part_roughness, paint_roughness, pm);
	ALBEDO *= mix(1.0, 0.45, daylight_lens * step(0.5, lamp_tag_levels.z));
	// Emission is reserved for the existing lamps and an explicitly requested
	// cosmetic glow (default zero). Reflections come from the actual environment.
	EMISSION = lamp + road_reflection * paint.rgb * max(glow, 0.0) * pm;
}
