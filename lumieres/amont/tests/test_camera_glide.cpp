// Caméra qui glisse (PGM, volet 10). ./tests/lancer.sh camera_glide
#include "glide.h"
#include <cmath>
#include <cstdio>

static int failures = 0;
#define CHECK(c) do { if (!(c)) { std::printf("FAIL %s:%d %s\n", __FILE__, __LINE__, #c); ++failures; } } while (0)
static bool zero(camera::Offset o) { return std::fabs(o.x) < 1e-4f && std::fabs(o.y) < 1e-4f; }

int main() {
    { // camera_un_pas_glisse
        camera::Glide g;
        g.view(10, 10, 5, 32, 0.5);
        g.view(11, 10, 5, 32, 1.0);
        CHECK(std::fabs(g.offset(1.0).x - 32.0f) < 1e-3f);
        const float mid = g.offset(1.06).x;
        CHECK(mid > 0.0f && mid < 32.0f);
        CHECK(zero(g.offset(1.12)));
    }
    { // camera_saut_lointain_sans_glissement
        camera::Glide g;
        g.view(10, 10, 5, 32, 0.5);
        g.view(30, 10, 5, 32, 1.0);
        CHECK(zero(g.offset(1.0)));
    }
    { // camera_changement_etage_sans_glissement
        camera::Glide g;
        g.view(10, 10, 5, 32, 0.5);
        g.view(11, 10, 4, 32, 1.0);
        CHECK(zero(g.offset(1.0)));
    }
    { // camera_pas_successifs_se_cumulent
        camera::Glide g;
        g.view(10, 10, 5, 32, 0.0);
        g.view(11, 10, 5, 32, 1.0);
        g.view(12, 10, 5, 32, 1.05);
        const float x = g.offset(1.05).x;
        CHECK(x > 32.0f && x < 64.0f);
        CHECK(zero(g.offset(1.05 + camera::DUREE)));
    }
    { // camera_finit_toujours_a_zero
        camera::Glide g;
        g.view(10, 10, 5, 32, 0.0);
        g.view(10, 9, 5, 32, 2.0);
        CHECK(g.offset(2.0).y < 0.0f);
        CHECK(g.active(2.05));
        CHECK(zero(g.offset(2.0 + camera::DUREE)) && !g.active(2.0 + camera::DUREE));
        CHECK(zero(g.offset(50.0)) && !g.active(50.0));
    }
    { // camera_zoom_sans_glissement : le jeu recentre la vue en changeant la taille des cases
        camera::Glide g;
        g.view(10, 10, 5, 32, 0.5);
        g.view(13, 12, 5, 40, 1.0);
        CHECK(zero(g.offset(1.0)));
        g.view(14, 12, 5, 40, 2.0); // puis un pas normal glisse
        CHECK(std::fabs(g.offset(2.0).x - 40.0f) < 1e-3f);
        g.view(14, 12, 5, 32, 2.05); // zoom en plein glissement : on s'arrête net
        CHECK(zero(g.offset(2.05)));
    }
    { // première vue : rien à faire glisser
        camera::Glide g;
        g.view(10, 10, 5, 32, 1.0);
        CHECK(zero(g.offset(1.0)));
    }
    std::printf(failures ? "%d échec(s)\n" : "OK\n", failures);
    return failures ? 1 : 0;
}
