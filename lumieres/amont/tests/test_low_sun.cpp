// PGM : au soleil rasant, l'ombre est plus claire et son bord plus flou ; à midi rien ne change.
#include "sky.h"
#include "sun_shadow.h"
#include <cstdio>
static int bad = 0;
#define CHECK(x) do { if (!(x)) { std::printf("line %d: %s\n", __LINE__, #x); bad = 1; } } while (0)
int main() {
    sky::State s{};
    s.shadow_strength = 0.68f;
    s.elevation = 0.05f;
    const auto low = sun_shadow::soften_low_sun(s);
    CHECK(low.shadow_strength > 0.30f && low.shadow_strength < 0.36f);
    CHECK(low.shadow_diffuse > 0.5f);
    s.elevation = 0.9f;
    const auto high = sun_shadow::soften_low_sun(s);
    CHECK(high.shadow_strength == s.shadow_strength && high.shadow_diffuse == 0);
    float last = 0;
    for (float e = 0.01f; e < 1; e += 0.01f) { // pas de saut pendant la journée
        s.elevation = e;
        const float now = sun_shadow::soften_low_sun(s).shadow_strength;
        CHECK(now >= last && (last == 0 || now - last < 0.02f));
        last = now;
    }
    s.shadow_diffuse = 0.9f; s.elevation = 0.05f;
    CHECK(sun_shadow::soften_low_sun(s).shadow_diffuse == 0.9f); // les nuages gardent la main
    s.shadow_strength = 0;
    CHECK(sun_shadow::soften_low_sun(s).shadow_strength == 0);
    return bad;
}
