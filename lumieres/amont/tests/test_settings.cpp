// Réglages PGM gardés d'une partie à l'autre (volet 10). ./tests/lancer.sh settings
#include "settings.h"
#include <cstdio>
#include <fstream>
static int failures = 0;
#define CHECK(c) do { if (!(c)) { std::printf("FAIL %s:%d %s\n", __FILE__, __LINE__, #c); ++failures; } } while (0)
int main() {
    const std::filesystem::path p = "/tmp/pgm_settings.conf";
    settings::Values d;
    CHECK(d.camera && d.grade == 40);
    settings::Values a, b;
    a.camera = false; a.grade = 20;
    CHECK(settings::save(p, a) && settings::load(p, b));
    CHECK(!b.camera && b.grade == 20);
    // ancien fichier sans ces lignes, ou valeur folle : on garde les défauts
    { std::ofstream f(p, std::ios::trunc); f << "ambient 30\ngrade 400\ncamera 7\nwind 1\n"; }
    settings::Values c;
    CHECK(settings::load(p, c));
    CHECK(c.ambient == 30 && c.camera && c.grade == 40);
    std::filesystem::remove(p);
    std::printf(failures ? "%d échec(s)\n" : "OK\n", failures);
    return failures ? 1 : 0;
}
