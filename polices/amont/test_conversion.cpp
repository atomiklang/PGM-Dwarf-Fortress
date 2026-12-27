// Tests de conversion.h : une police du système convertie, puis vérifiée.
#include "conversion.h"
#include <cstdlib>
int main(int argc, char **argv) {
    int e = 0; std::string err; int l = 0, h = 0;
    const char *ttf = argc > 1 ? argv[1] : nullptr;
    if (!ttf) { std::puts("ECHEC : police de test manquante"); return 1; }
    const int n = pgm_polices::convertir(ttf, "/tmp/pgm-test-police.png", 12, err);
    if (n < 150) { std::printf("convertir : %d (%s)\n", n, err.c_str()); ++e; }
    if (!pgm_polices::verifier("/tmp/pgm-test-police.png", l, h, err) || l != 128 || h != 192) { std::printf("verifier : %d %d %s\n", l, h, err.c_str()); ++e; }
    if (pgm_polices::convertir("/etc/hostname", "/tmp/x.png", 16, err) != -1) { std::puts("un fichier non-police est accepté"); ++e; }
    if (pgm_polices::verifier("/etc/hostname", l, h, err)) { std::puts("un non-PNG est accepté"); ++e; }
    std::puts(e ? "ECHEC test_conversion" : "OK test_conversion");
    return e;
}
