// PGM (volet 10) : retouche des couleurs en GLSL, même formule que grade.h.
#pragma once

namespace glow_gl {

constexpr const char *GRADE_FRAGMENT = R"glsl(#version 130
uniform sampler2D Copy;
uniform vec4 Area; // xy = coin bas-gauche de la copie (pixels GL), zw = 1 / taille
uniform vec4 Grade; // x = force
in vec2 v_tile;
out vec4 color;
float curve(float x) { x = clamp(x, 0.0, 1.0); return x + 0.8 * (x * x * (3.0 - 2.0 * x) - x); }
void main() {
    vec3 c = texture(Copy, (gl_FragCoord.xy - Area.xy) * Area.zw).rgb;
    float lum = dot(c, vec3(0.2126, 0.7152, 0.0722));
    vec3 s = clamp(vec3(lum) + (c - vec3(lum)) * 1.45, 0.0, 1.0);
    vec3 g = vec3(curve(s.r), curve(s.g), curve(s.b));
    color = vec4(mix(c, g, Grade.x), 1.0);
}
)glsl";

} // namespace glow_gl
