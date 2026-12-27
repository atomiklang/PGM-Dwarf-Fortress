// Tests de detecter() : paires de symboles de qualité sur une ligne CP437.
#include <cassert>
#include <cstdio>
#include <cstring>
#include "detection.h"
using namespace pgm_qualite;
static std::vector<Paire> d(const char *s) { return detecter((const uint8_t *)s, (int)strlen(s)); }
int main() {
    auto p = d(" -pioche- "); assert(p.size() == 1 && p[0].couleur == 10 && p[0].debut == 1 && p[0].fin == 8);
    assert(d("*epee en acier*").size() == 1 && d("*epee en acier*")[0].couleur == 11);
    assert(d("\xF0hache\xF0")[0].couleur == 13);
    assert(d("\x0F" "couronne\x0F")[0].couleur == 14);
    assert(d("+pic+")[0].couleur == 9);
    assert(d("rez-de-chaussee").empty());
    assert(d("12-15").empty());
    assert(d("- liste -").empty());
    assert(d("-pioche").empty());
    p = d("\xAE*epee*\xAF"); assert(p.size() == 1 && p[0].debut == 1 && p[0].fin == 6);
    p = d("{+hache+}"); assert(p.size() == 1 && p[0].debut == 1);
    p = d("x-pioche-x"); assert(p.size() == 1 && p[0].debut == 1 && p[0].fin == 8);
    assert(d("-a- -b-").size() == 2);
    assert(d("*\x82p\x82" "e*").size() == 1);   // lettres accentuées CP437
    puts("OK test_detection");
}
