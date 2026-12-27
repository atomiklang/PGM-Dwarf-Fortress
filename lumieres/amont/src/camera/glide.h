// PGM (volet 10) : caméra qui glisse. Quand la vue avance d'une ou quelques cases,
// la carte est dessinée décalée de ce pas (en pixels), puis le décalage revient à zéro
// en DUREE secondes. Saut lointain, changement d'étage ou zoom : pas de glissement.
#pragma once

#include <cmath>
#include <cstdlib>

namespace camera {

constexpr double DUREE = 0.12;  // secondes
constexpr int SAUT_MAX = 8;     // au-delà (en cases), la vue saute sans glisser

struct Offset { float x = 0, y = 0; };

class Glide {
public:
    // À appeler à chaque image avec la position de la vue (coin, en cases) et la taille
    // d'une case en pixels.
    void view(int x, int y, int z, int tile_px, double now) {
        if (known_ && (x != x_ || y != y_ || z != z_ || tile_px != tile_px_)) {
            const int dx = x - x_, dy = y - y_;
            if (z != z_ || tile_px != tile_px_ || std::abs(dx) > SAUT_MAX || std::abs(dy) > SAUT_MAX) {
                start_ = {};
            } else {
                const Offset left = offset(now);
                // La vue avance vers +x : le contenu doit encore glisser vers -x, donc
                // il est dessiné décalé de +dx cases au départ.
                start_.x = left.x + static_cast<float>(dx * tile_px);
                start_.y = left.y + static_cast<float>(dy * tile_px);
            }
            t0_ = now;
        }
        x_ = x; y_ = y; z_ = z; tile_px_ = tile_px; known_ = true;
    }

    Offset offset(double now) const {
        const double u = (now - t0_) / DUREE;
        if (u >= 1.0 || (start_.x == 0 && start_.y == 0)) return {};
        const double v = u <= 0.0 ? 0.0 : u;
        const float rest = static_cast<float>(1.0 - v * v * (3.0 - 2.0 * v)); // smoothstep
        return {start_.x * rest, start_.y * rest};
    }

    bool active(double now) const {
        const Offset o = offset(now);
        return o.x != 0 || o.y != 0;
    }

private:
    bool known_ = false;
    int x_ = 0, y_ = 0, z_ = 0, tile_px_ = 0;
    Offset start_;
    double t0_ = 0;
};

} // namespace camera
