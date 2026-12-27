shader_type spatial;
render_mode skip_vertex_transform, cull_disabled, depth_draw_never, specular_disabled, ambient_light_disabled, shadows_disabled;
#include "res://assets/shaders/winter/contact_spray.gdshaderinc"
uniform vec4 sky_fill : source_color = vec4(0.91,0.91,0.90,1.0);
uniform float lamp_gain = 0.055;

void fragment() {
    float density = spray_density(UV,kind,opacity,ground_clearance);
    if (density < 0.022) { discard; }
    float core = smoothstep(0.22,0.75,density);
    ALBEDO = vec3(1.0);
    // Snow scatters light through a volume. A billboard face is not a solid
    // Lambertian surface turning with the camera. Grade the volume's sky fill
    // with the actual winter preset and shade dense cores without a hue shift.
    EMISSION = sky_fill.rgb * (kind == 1 ? 0.92 : (1.0-0.12*core));
    ROUGHNESS = 1.0;
    ALPHA = density;
}

void light() {
    if (!LIGHT_IS_DIRECTIONAL) {
        // Angle-independent soft scattering by the real local headlights and
        // brake lamps. Bound the high-energy centre of nearby contact emitters.
        vec3 energy = ATTENUATION * LIGHT_COLOR / PI;
        DIFFUSE_LIGHT += lamp_gain * energy / (vec3(1.0) + energy);
    }
}
