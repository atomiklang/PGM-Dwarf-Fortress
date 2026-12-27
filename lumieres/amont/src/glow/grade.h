// PGM (volet 10) : retouche finale des couleurs de la carte — un peu plus de contraste
// (courbe douce en S) et un peu plus de couleur. Même formule que grade_glsl.h.
#pragma once

#include <algorithm>

namespace grade {

struct Rgb { float r, g, b; };

constexpr float CONTRAST = 0.8f;    // part de la courbe en S
constexpr float SATURATION = 1.45f; // écart au gris multiplié par

inline float curve(float x) {
    x = std::clamp(x, 0.0f, 1.0f);
    return x + CONTRAST * (x * x * (3 - 2 * x) - x);
}

// strength dans [0,1] : 0 rend la couleur telle quelle.
inline Rgb apply(const Rgb &c, float strength) {
    const float lum = 0.2126f * c.r + 0.7152f * c.g + 0.0722f * c.b;
    const auto sat = [&](float v) { return std::clamp(lum + (v - lum) * SATURATION, 0.0f, 1.0f); };
    const Rgb graded{curve(sat(c.r)), curve(sat(c.g)), curve(sat(c.b))};
    return {c.r + (graded.r - c.r) * strength, c.g + (graded.g - c.g) * strength,
            c.b + (graded.b - c.b) * strength};
}

} // namespace grade
