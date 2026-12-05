// Nitro Wheelz textured factory body (issue #109, A86 KITSUNE / KAIJU): the body keeps the
// detail of the owner's AI concept as a BAKED texture (tools/car_factory/blender/a86_recipe.py)
// instead of flat colour regions, and stays repaintable:
//  * albedo_tex: the cleaned AI colour (logos / text / plate / badge removed, recoloured lamp
//    panels), sRGB;
//  * mask_tex (linear data): R = paint (follows the texture's own colour edge), G = paint
//    detail (luma over its local mean x 0.5: panel gaps, vents; no baked lighting), B = lamp
//    tag x 40 (1 main, 2 fog, 3 tail / brake, 4 indicator, 5 reverse; nearest sampling).
// Paint areas use the SAME clear-coat model and uniform names as nitro_car_paint.gdshader
// (glb_car.gd apply_paint drives both); the lamp uniforms match nitro_car_atlas.gdshader's
// lamp-tag mode (car_lamps.gd drives both).
shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;

uniform float variant_slot = 0.0;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D mask_tex : hint_default_black, filter_linear_mipmap, repeat_disable;
uniform sampler2D mask_tag_tex : hint_default_black, filter_nearest, repeat_disable;

uniform vec4 paint : source_color = vec4(0.93, 0.93, 0.92, 1.0);
uniform float roughness : hint_range(0.0, 1.0) = 0.20;
uniform float metallic : hint_range(0.0, 1.0) = 0.0;
uniform float gloss : hint_range(0.0, 3.0) = 1.0;
uniform float rim : hint_range(0.0, 3.0) = 0.6;
uniform float glow : hint_range(0.0, 8.0) = 0.0;
uniform vec4 studio : source_color = vec4(0.97, 0.97, 1.0, 1.0);
uniform float road_reflection = 1.0;
uniform vec4 floor_tint : source_color = vec4(0.11, 0.11, 0.13, 1.0);
uniform float body_shade : hint_range(0.0, 1.0) = 0.27;
uniform vec4 shade_tint : source_color = vec4(1.0, 0.94, 0.84, 1.0);
uniform float depth : hint_range(0.0, 1.0) = 0.24;
uniform float coat : hint_range(0.5, 3.0) = 1.4;
uniform float horizon : hint_range(0.0, 2.0) = 1.0;
uniform float horizon_sharp : hint_range(0.01, 0.5) = 0.07;
// accepted for interface parity with the paint shader (no livery on textured bodies)
uniform sampler2D livery_tex : source_color, hint_default_transparent, filter_linear_mipmap, repeat_disable;
uniform float livery_on : hint_range(0.0, 1.0) = 0.0;
// non-paint (texture) parts: trim, lamps, grille, aero
uniform float trim_roughness : hint_range(0.0, 1.0) = 0.45;
uniform float trim_gloss : hint_range(0.0, 2.0) = 0.55;
// paint detail range (panel gaps darken, nothing brightens much)
uniform vec2 detail_range = vec2(0.30, 1.12);
// detail above x fades to flat paint by y
uniform vec2 detail_keep = vec2(0.62, 0.90);

// lamps (car_lamps.gd)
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
	// mild variations are reflections painted into the AI texture: flatten them; deep ones
	// (panel gaps, vents, seams) stay
	detail = mix(detail, 1.0, smoothstep(detail_keep.x, detail_keep.y, detail));
	vec3 n = normalize(NORMAL);
	vec3 v = normalize(VIEW);
	vec3 nw = normalize((INV_VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float ndv = clamp(dot(n, v), 0.0, 1.0);
	vec3 r = reflect(-v, n);
	vec3 rw = (INV_VIEW_MATRIX * vec4(r, 0.0)).xyz;
	// --- paint (nitro_car_paint.gdshader model)
	float key = smoothstep(0.93, 0.99, dot(r, normalize(vec3(-0.55, 0.62, 0.56)))) * coat;
	float fill = smoothstep(0.90, 0.995, dot(r, normalize(vec3(0.70, 0.30, 0.65)))) * 0.40;
	float strip = smoothstep(0.050, 0.0, abs(r.y - 0.80 - r.x * 0.18)) * 0.60;
	float hz = smoothstep(-horizon_sharp, horizon_sharp, rw.y + 0.02);
	vec3 sky = studio.rgb * (0.56 + 0.24 * smoothstep(0.15, 0.85, rw.y) + metallic * 0.25);
	vec3 ground = floor_tint.rgb * 0.55;
	vec3 env = studio.rgb * (key * 1.2 + fill + strip) + mix(ground, sky, hz) * horizon;
	float f0 = mix(0.04, 0.80, metallic);
	float fres = f0 + (1.0 - f0) * pow(1.0 - ndv, 5.0);
	float up = smoothstep(-0.60, 0.85, nw.y);
	float lit = mix(1.0 - body_shade, 1.0, up);
	vec3 pc = paint.rgb * detail;
	vec3 pbase = pc * lit * mix(shade_tint.rgb, vec3(1.0), up);
	float l = dot(pbase, vec3(0.299, 0.587, 0.114));
	pbase = mix(vec3(l), pbase, 1.0 + 0.12 * (1.0 - up));
	pbase *= mix(1.0, 1.0 - depth, pow(1.0 - ndv, 1.6));
	vec3 ptint = mix(vec3(1.0), paint.rgb * 1.3 + 0.06, metallic);
	vec3 p_emit = env * ptint * gloss * mix(fres, 1.0, 0.095 + metallic * 0.50)
		+ studio.rgb * (key + strip) * gloss * 0.35
		+ studio.rgb * pow(1.0 - ndv, 4.0) * rim * 0.14
		+ paint.rgb * glow;
	// --- texture parts: the AI colour with a soft studio reflection
	float tw = mix(0.06, 0.6, trim_roughness);
	float thz = smoothstep(-tw, tw, rw.y + 0.03);
	vec3 t_env = studio.rgb * (key * 0.6 + fill * 0.5) + mix(floor_tint.rgb * 0.5, studio.rgb * 0.55, thz);
	float tfres = 0.04 + 0.96 * pow(1.0 - ndv, 5.0);
	vec3 t_emit = t_env * trim_gloss * pow(1.0 - trim_roughness, 1.6) * mix(tfres, 1.0, 0.12);
	ALBEDO = mix(tex, pbase * (1.0 - metallic * 0.55), pm);
	ROUGHNESS = mix(trim_roughness, roughness, pm);
	METALLIC = metallic * 0.6 * pm;
	SPECULAR = 0.5;
	vec3 lamp = vec3(0.0);
	float daylight_lens = 0.0;
	if (lamp_tags) {
		float t = floor(texture(mask_tag_tex, UV).b * 255.0 / 40.0 + 0.5);
		// the lit part of a lamp follows its lens in the texture (bright lens, dark housing)
		float lens = smoothstep(0.08, 0.55, dot(tex, vec3(0.2126, 0.7152, 0.0722)));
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
	ALBEDO *= mix(1.0, 0.45, daylight_lens * step(0.5, lamp_tag_levels.z));
	EMISSION = road_reflection * mix(t_emit, p_emit, pm) + lamp;
}
