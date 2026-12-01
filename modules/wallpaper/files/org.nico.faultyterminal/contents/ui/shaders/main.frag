#version 440
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float uTime;
    float uClock;
    float uScale;
    vec2 uGrid;
    float uDigitSize;
    float uScanline;
    float uGlitch;
    float uFlicker;
    float uCA;
    float uDither;
    float uCurvature;
    vec3 uTint;
    float uBrightness;
    float uGlow;
    float uMouseGlow;
    float uVignette;
    int uGlyphs;
    float uAspect;
    vec2 uTexel;
    vec2 uCellCount;
    vec2 uOrigin;
    vec4 uClick0;
    vec4 uClick1;
    vec4 uClick2;
    vec4 uClick3;
    int uClickMode;
    float uClickSeconds;
};

layout(binding = 1) uniform sampler2D uCellsA;
layout(binding = 2) uniform sampler2D uCellsB;

// Faulty Terminal - main raster pass.
// Port of the React Bits "Faulty Terminal" fragment shader.

float time;
float clickTear;
float clickSplit;
float pixelHeat;

float hash21(vec2 p) {
    p = fract(p * 234.56);
    p += dot(p, p + 34.56);
    return fract(p.x * p.y);
}

float hashCell(vec2 p) {
    vec3 q = fract(vec3(p.xyx) * 0.1031);
    q += dot(q, q.yzx + 33.33);
    return fract((q.x + q.y) * q.z);
}

vec4 sampleCell(sampler2D tex, vec2 worldCell) {
    vec2 idx = worldCell - uOrigin;
    vec2 clamped = clamp(idx, vec2(0.0), uCellCount - 1.0);
    // texture origin of a ShaderEffectSource is the top-left corner
    vec2 uv = vec2((clamped.x + 0.5) / uCellCount.x,
                   1.0 - (clamped.y + 0.5) / uCellCount.y);
    float mask = step(0.0, idx.x) * step(idx.x, uCellCount.x - 1.0)
               * step(0.0, idx.y) * step(idx.y, uCellCount.y - 1.0);
    return texture(tex, uv) * mask;
}

float ringValue(float n, vec4 a, vec4 b) {
    if (n < 0.5) return a.x;
    if (n < 1.5) return a.y;
    if (n < 2.5) return a.z;
    if (n < 4.5) return a.w;
    if (n < 5.5) return b.x;
    return b.y;
}

float digit(vec2 p) {
    vec2 cell = floor(p * uGrid);
    vec4 a = sampleCell(uCellsA, cell);
    vec4 b = sampleCell(uCellsB, cell);

    float boost = 1.0 + b.w * uMouseGlow * 1.3;
    pixelHeat = max(pixelHeat, b.w);

    vec2 q = fract(p * uGrid) * uDigitSize;
    float px5 = q.x * 5.0;
    float py5 = (1.0 - q.y) * 5.0;
    float x = fract(px5);
    float y = fract(py5);
    float i = floor(py5) - 2.0;
    float j = floor(px5) - 2.0;
    float inside = step(0.0, q.x) * step(q.x, 1.0) * step(0.0, q.y) * step(q.y, 1.0);

    float n = i * i + j * j;
    float on = ringValue(n, a, b);

    if (uGlyphs == 1) {
        vec2 d = vec2(x, y) - 0.5;
        float radius = 0.36 + 0.06 * on;
        float edge = 0.075;
        float dotMask = 1.0 - smoothstep(radius - edge, radius + edge, length(d));
        return inside * on * dotMask * boost * (0.55 + 0.45 * (1.0 - length(d) / 0.5));
    }

    float brightness = on * (0.2 + y * 0.8) * (0.75 + x * 0.25);
    return inside * brightness * boost;
}

float onOff(float a, float b, float c) {
    return step(c, sin(uTime + a * cos(uTime * b))) * uFlicker;
}

float displace(vec2 look) {
    float y = look.y - mod(uTime * 0.25, 1.0);
    float window = 1.0 / (1.0 + 50.0 * y * y);
    return sin(look.y * 20.0 + uTime) * 0.0125 * onOff(4.0, 2.0, 0.8) * (1.0 + cos(uTime * 60.0)) * window;
}

vec2 getLight(vec2 p) {
    float bar = step(mod(p.y + time * 20.0, 1.0), 0.2) * 0.4 + 1.0;
    bar *= uScanline;

    float displacement = displace(p);
    p.x += displacement;

    if (uGlitch != 1.0) {
        p.x += displacement * (uGlitch - 1.0);
    }

    p.x += clickTear;

    float middle = digit(p);

    float off = 0.002;
    float sum = digit(p + vec2(-off, -off)) + digit(p + vec2(0.0, -off)) + digit(p + vec2(off, -off))
              + digit(p + vec2(-off, 0.0)) + digit(p + vec2(0.0, 0.0)) + digit(p + vec2(off, 0.0))
              + digit(p + vec2(-off, off)) + digit(p + vec2(0.0, off)) + digit(p + vec2(off, off));

    return vec2(0.9 * middle, sum * 0.1 * bar);
}

float glowAt(vec2 p) {
    vec2 cell = floor(p * uGrid);
    float total = 0.0;
    for (int oy = -1; oy <= 1; oy++) {
        for (int ox = -1; ox <= 1; ox++) {
            vec2 c = cell + vec2(float(ox), float(oy));
            vec4 a = sampleCell(uCellsA, c);
            vec4 b = sampleCell(uCellsB, c);
            float emission = uGlyphs == 1
                ? max(a.x, b.z) * (0.35 + 0.65 * b.z) * 0.45
                : (a.x + 4.0 * (a.y + a.z + a.w + b.y) + 8.0 * b.x) / 25.0;
            emission *= 1.0 + b.w * uMouseGlow * 1.6;
            vec2 d = p * uGrid - (c + 0.5);
            total += emission * exp(-dot(d, d) / 0.5);
        }
    }
    return total;
}

vec2 barrel(vec2 uv) {
    vec2 c = uv * 2.0 - 1.0;
    float r2 = dot(c, c);
    c *= 1.0 + uCurvature * r2;
    return c * 0.5 + 0.5;
}

void main() {
    time = uTime * 0.333333;
    vec2 uv = vec2(qt_TexCoord0.x, 1.0 - qt_TexCoord0.y);

    if (uCurvature != 0.0) {
        uv = barrel(uv);
    }

    clickTear = 0.0;
    clickSplit = 0.0;

    if (uClickMode > 0) {
        vec4 clicks[4];
        clicks[0] = uClick0;
        clicks[1] = uClick1;
        clicks[2] = uClick2;
        clicks[3] = uClick3;

        for (int k = 0; k < 4; k++) {
            vec4 click = clicks[k];
            if (click.w <= 0.0) continue;
            float age = uClock - click.z;
            if (age < 0.0 || age > uClickSeconds) continue;
            float life = age / uClickSeconds;
            float envelope = (1.0 - life) * (1.0 - life);
            if (uClickMode == 1) {
                float tick = floor(age * 30.0);
                float bands = 14.0 + 26.0 * hashCell(vec2(click.z, tick * 0.37));
                float row = floor(uv.y * bands);
                float pickRow = hashCell(vec2(row + tick * 7.0, click.z * 17.0));
                float torn = step(0.42, pickRow);
                float reach = exp(-abs(uv.y - click.y) * 2.5);
                float shift = (hashCell(vec2(row * 1.7 + tick, click.z)) - 0.5) * 0.22;
                clickTear += shift * torn * envelope * reach;
                clickSplit = max(clickSplit, envelope * reach * (0.4 + 0.6 * torn));
            } else {
                vec2 aspect = vec2(uAspect, 1.0);
                vec2 delta = (uv - click.xy) * aspect;
                float dist = length(delta);
                float front = age * 1.6;
                float band = exp(-pow((dist - front) / 0.18, 2.0));
                float wave = sin((dist - front) * 40.0) * band;
                uv += delta / aspect * wave * 0.05 * envelope;
                clickSplit = max(clickSplit, envelope * band);
            }
        }
    }

    vec2 p = uv * uScale;
    pixelHeat = 0.0;
    vec2 lightG = getLight(p);
    float heat = pixelHeat;
    vec2 lightR = lightG;
    vec2 lightB = lightG;

    float split = uCA + clickSplit * 6.0;
    if (split != 0.0) {
        vec2 ca = vec2(split) * uTexel;
        lightR = getLight(p + ca);
        lightB = getLight(p - ca);
    }

    if (uGlow > 0.0) {
        float bloom = uGlow * 0.2 * glowAt(p);
        lightR.y += bloom;
        lightG.y += bloom;
        lightB.y += bloom;
    }

    vec3 core = vec3(lightR.x, lightG.x, lightB.x);
    vec3 halo = vec3(lightR.y, lightG.y, lightB.y);
    vec3 raw = core + halo;

    vec3 luma = vec3(0.2126, 0.7152, 0.0722);
    float peak = max(uTint.r, max(uTint.g, uTint.b));
    float phosphor = clamp(uGlow, 0.0, 1.0);
    vec3 vividTint = clamp(mix(vec3(dot(uTint, luma)), uTint, 1.0 + 0.8 * phosphor), 0.0, 1.0);
    vec3 coreTint = mix(uTint, vec3(peak), phosphor * 0.45 * smoothstep(0.45, 0.9, core));
    vec3 col = core * coreTint + halo * vividTint;
    col += (vec3(1.0) - uTint) * min(raw, vec3(1.0)) * heat * uMouseGlow * 0.6;
    col *= uBrightness;

    if (uVignette > 0.0) {
        float edge = 0.04 + 0.22 * uVignette;
        vec2 fade = smoothstep(vec2(0.0), vec2(edge), uv) * smoothstep(vec2(0.0), vec2(edge), 1.0 - uv);
        float mask = fade.x * fade.y;
        mask = mask * mask * (3.0 - 2.0 * mask);
        float keep = mix(1.0, mask, clamp(uVignette * 1.5, 0.0, 1.0));
        col *= keep;
    }

    if (uDither > 0.0) {
        float rnd = hash21(gl_FragCoord.xy);
        col += (rnd - 0.5) * (uDither * 0.003922);
    }

    col = clamp(col, 0.0, 1.0);
    fragColor = vec4(col, max(col.r, max(col.g, col.b)));
}
