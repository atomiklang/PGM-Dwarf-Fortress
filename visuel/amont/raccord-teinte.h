#pragma once
#include <algorithm>

namespace pgm_visuel {
enum Bord : unsigned { gauche = 1, droite = 2, haut = 4, bas = 8 };

inline float opacite_raccord(unsigned bords, int x, int y, int taille) {
    constexpr float largeur = 7.f; // pixels sur la tuile 32 × 32
    int distance = taille;
    if (bords & gauche) distance = std::min(distance, x);
    if (bords & droite) distance = std::min(distance, taille - 1 - x);
    if (bords & haut) distance = std::min(distance, y);
    if (bords & bas) distance = std::min(distance, taille - 1 - y);
    const float t = std::clamp(distance / largeur, 0.f, 1.f);
    return t * t * (3.f - 2.f * t);
}
}
