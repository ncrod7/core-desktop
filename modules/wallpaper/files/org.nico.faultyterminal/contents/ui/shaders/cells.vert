#version 440
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec2 qt_TexCoord0;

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

void main() {
    qt_TexCoord0 = qt_MultiTexCoord0;
    gl_Position = qt_Matrix * qt_Vertex;
}
