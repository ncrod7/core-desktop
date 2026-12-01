#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 uCellCount;
    vec2 uOrigin;
    vec2 uGrid;
    float uScale;
    float uTime;
    float uStepTime;
    float uDecay;
    float uNoiseAmp;
    float uMouseStrength;
    float uHover;
    float uIntro;
    float uUseMouse;
    float uUseIntro;
    int uPass;
    vec2 uM0;
    vec2 uM1;
    vec2 uM2;
    vec2 uM3;
    vec2 uM4;
    vec2 uM5;
};

// Faulty Terminal - cell simulation pass.
// One texel per glyph cell. Port of the React Bits "Faulty Terminal" cell shader.
// Pass 0 -> (ring0, ring1, ring2, ring4), pass 1 -> (ring5, ring8, level, heat).
// The phosphor feedback buffer of the original is approximated by evaluating the
// analytic pattern at a few past instants, so the pass stays stateless.

float gT;

float noise(vec2 p) {
    return sin(p.x * 10.0) * sin(p.y * (3.0 + sin(gT * 0.090909))) + 0.2;
}

mat2 rotate(float angle) {
    float c = cos(angle);
    float s = sin(angle);
    return mat2(c, -s, s, c);
}

float fbm(vec2 p) {
    p *= 1.1;
    float f = 0.0;
    float amp = 0.5 * uNoiseAmp;
    mat2 modify = rotate(gT * 0.02);
    f += amp * noise(p);
    p = modify * p * 2.0;
    amp *= 0.454545;
    f += amp * noise(p);
    p = modify * p * 2.0;
    amp *= 0.454545;
    f += amp * noise(p);
    return f;
}

float pattern(vec2 p) {
    vec2 offset1 = vec2(1.0);
    vec2 offset0 = vec2(0.0);
    mat2 rot01 = rotate(0.1 * gT);
    mat2 rot1 = rotate(0.1);
    vec2 q = vec2(fbm(p + offset1), fbm(rot01 * p + offset1));
    vec2 r = vec2(fbm(rot1 * q + offset0), fbm(q + offset0));
    return fbm(p + r);
}

float intensityAt(vec2 s, float t, vec2 m, out float lift) {
    gT = t * 0.333333;
    float intensity = pattern(s * 0.1) * 1.3 - 0.03;
    lift = 0.0;
    if (uUseMouse > 0.5) {
        vec2 mouseWorld = m * uScale;
        float distToMouse = distance(s, mouseWorld);
        float influence = exp(-distToMouse * 8.0) * uMouseStrength * 10.0;
        intensity += influence;
        intensity += sin(distToMouse * 20.0 - t * 5.0) * 0.1 * influence;
        lift = influence;
    }
    return intensity;
}

void main() {
    // row 0 of the source item is the top of the screen, the pattern is y-up
    vec2 row = floor(qt_TexCoord0 * uCellCount);
    vec2 worldCell = vec2(row.x, uCellCount.y - 1.0 - row.y);
    vec2 s = (worldCell + uOrigin + 0.5) / uGrid;

    vec2 hist[6];
    hist[0] = uM0;
    hist[1] = uM1;
    hist[2] = uM2;
    hist[3] = uM3;
    hist[4] = uM4;
    hist[5] = uM5;

    float r0 = 0.0;
    float r1 = 0.0;
    float r2 = 0.0;
    float r4 = 0.0;
    float r5 = 0.0;
    float r8 = 0.0;
    float liftNow = 0.0;
    float intensityNow = 0.0;

    for (int k = 0; k < 6; k++) {
        float weight = pow(uDecay, float(k));
        float lift = 0.0;
        float intensity = intensityAt(s, uTime - float(k) * uStepTime, hist[k], lift);
        if (k == 0) {
            intensityNow = intensity;
            liftNow = lift;
        }
        r0 = max(r0, step(0.1, intensity) * weight);
        r1 = max(r1, step(0.1, intensity - 0.0625) * weight);
        r2 = max(r2, step(0.1, intensity - 0.125) * weight);
        r4 = max(r4, step(0.1, intensity - 0.25) * weight);
        r5 = max(r5, step(0.1, intensity - 0.3125) * weight);
        r8 = max(r8, step(0.1, intensity - 0.5) * weight);
    }

    float delay = fract(sin(dot(s, vec2(12.9898, 78.233))) * 43758.5453) * 0.8;
    float progress = clamp((uIntro - delay) / 0.2, 0.0, 1.0);
    float fadeAlpha = smoothstep(0.0, 1.0, progress);
    float strike = sin(3.14159265 * progress) * step(0.1, intensityNow);

    if (uUseIntro > 0.5) {
        r0 *= fadeAlpha;
        r1 *= fadeAlpha;
        r2 *= fadeAlpha;
        r4 *= fadeAlpha;
        r5 *= fadeAlpha;
        r8 *= fadeAlpha;
    } else {
        strike = 0.0;
    }

    float level = clamp((intensityNow - 0.1) / 0.6, 0.0, 1.0);
    float heat = max(clamp(liftNow / 3.0, 0.0, 1.0) * uHover, strike);

    if (uPass == 0) {
        fragColor = vec4(r0, r1, r2, r4);
    } else {
        fragColor = vec4(r5, r8, level, heat);
    }
}
