// Test de la table CP437 (ordre des caractères dans une police de Dwarf Fortress).
#include "cp437.h"
#include <cstdio>
int main() {
    int e = 0;
    auto v = [&](int i, unsigned u) { if (CP437[i] != u) { std::printf("CP437[%d]=%04X attendu %04X\n", i, CP437[i], u); ++e; } };
    v(0, 0); v(65, 'A'); v(130, 0x00E9); v(133, 0x00E0); v(135, 0x00E7); v(219, 0x2588); v(1, 0x263A); v(127, 0x2302); v(196, 0x2500);
    std::puts(e ? "ECHEC test_cp437" : "OK test_cp437");
    return e;
}
