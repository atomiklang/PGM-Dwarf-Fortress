// Retouche des couleurs (PGM, volet 10). ./tests/lancer.sh grade
#include "grade.h"
#include <cmath>
#include <cstdio>
static int failures = 0;
#define CHECK(c) do { if (!(c)) { std::printf("FAIL %s:%d %s\n", __FILE__, __LINE__, #c); ++failures; } } while (0)
static bool near(float a, float b) { return std::fabs(a - b) < 1e-4f; }
int main() {
    using grade::Rgb;
    // force nulle : rien ne change
    const Rgb c{0.3f, 0.5f, 0.2f};
    const Rgb same = grade::apply(c, 0.0f);
    CHECK(near(same.r, c.r) && near(same.g, c.g) && near(same.b, c.b));
    // noir reste noir, blanc reste dans [0,1]
    const Rgb k = grade::apply({0, 0, 0}, 1.0f);
    CHECK(near(k.r, 0) && near(k.g, 0) && near(k.b, 0));
    const Rgb w = grade::apply({1, 1, 1}, 1.0f);
    CHECK(w.r <= 1.0f && w.r > 0.85f);
    // courbe croissante
    float prev = -1;
    for (int i = 0; i <= 100; ++i) {
        const float v = grade::apply({i / 100.0f, i / 100.0f, i / 100.0f}, 1.0f).g;
        CHECK(v >= prev - 1e-5f);
        prev = v;
    }
    // un peu plus de couleur : l'écart entre canaux grandit
    const Rgb g = grade::apply(c, 1.0f);
    CHECK((g.g - g.b) / (g.g + 1e-6f) > (c.g - c.b) / c.g);
    // contraste : les tons sombres un peu plus sombres, les moyens pas écrasés
    CHECK(grade::apply({0.1f, 0.1f, 0.1f}, 1.0f).r < 0.1f);
    CHECK(grade::apply({0.5f, 0.5f, 0.5f}, 1.0f).r > 0.42f);
    std::printf(failures ? "%d échec(s)\n" : "OK\n", failures);
    return failures ? 1 : 0;
}
