#version 440
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec2 qt_TexCoord0;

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

void main() {
    qt_TexCoord0 = qt_MultiTexCoord0;
    gl_Position = qt_Matrix * qt_Vertex;
}
