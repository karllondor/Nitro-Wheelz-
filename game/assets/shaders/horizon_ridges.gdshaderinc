// VISUALS 2.0: distant mountains, a snow-capped cone and a tree line that live in
// the sky, so every circuit has a horizon without geometry, draw calls or a far
// plane. Shared by the sky and the cloud layer (clouds stay behind the peaks).
uniform float ridge_scale = 1.0;
uniform float landmark = 1.0;

// Nothing below is taller (tangent of the elevation).
const float RIDGE_LIMIT = 0.156;
const vec2 LANDMARK_DIR = vec2(0.80, -0.60);

float ridge_peak(float a, float f, float p) {
    return 1.0 - abs(sin(a * f + p));
}

// Heights are tangents of the elevation angle. Integer or half-integer
// frequencies close the ring at +-PI without a seam.
float ridge_far(float a) {
    float h = 0.020 + 0.060 * ridge_peak(a, 1.5, 0.4) * ridge_peak(a, 3.5, 1.3)
        + 0.022 * ridge_peak(a, 8.0, 2.0) + 0.007 * ridge_peak(a, 21.0, 0.5)
        + 0.0028 * ridge_peak(a, 57.0, 1.1);
    return h * ridge_scale;
}

float ridge_mid(float a) {
    float h = 0.010 + 0.034 * ridge_peak(a, 2.5, 2.2) * (0.55 + 0.45 * sin(a * 2.0 + 1.0))
        + 0.009 * ridge_peak(a, 13.0, 0.8) + 0.0030 * ridge_peak(a, 37.0, 1.9);
    return h * ridge_scale;
}

float ridge_near(float a) {
    float h = 0.007 + 0.006 * sin(a * 5.0 + 0.6) + 0.004 * sin(a * 11.0 + 2.1);
    return h * ridge_scale;
}

float ridge_landmark(vec2 dir, float a) {
    float along = dot(dir, LANDMARK_DIR);
    if (landmark < 0.5 || along < 0.7) {
        return 0.0;
    }
    float x = abs(dot(dir, vec2(-LANDMARK_DIR.y, LANDMARK_DIR.x)) / along);
    float body = pow(clamp(1.0 - x / 0.46, 0.0, 1.0), 2.1) * 0.205;
    return min(body, 0.150 + 0.0022 * sin(a * 170.0));
}

float ridge_top(vec2 dir, float a) {
    return max(max(ridge_far(a), ridge_mid(a)), ridge_landmark(dir, a));
}
