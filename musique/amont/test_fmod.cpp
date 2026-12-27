// Test : FMOD du jeu chargé à l'exécution, un .ogg lu en streaming (sortie audio nulle).
#include "fmod_dyn.h"
#include <chrono>
#include <cstdio>
#include <thread>
int main(int argc, char **argv) {
    if (argc < 3) { std::puts("usage: test_fmod <libfmod> <fichier.ogg>"); return 2; }
    pgm_musique::Lecteur l;
    std::string err;
    if (!l.ouvrir(argv[1], true, err)) { std::printf("ECHEC ouvrir: %s\n", err.c_str()); return 1; }
    if (!l.jouer(argv[2], 0.0f, err)) { std::printf("ECHEC jouer: %s\n", err.c_str()); return 1; }
    for (int i = 0; i < 10; ++i) { l.mettre_a_jour(); std::this_thread::sleep_for(std::chrono::milliseconds(100)); }
    if (!l.joue()) { std::puts("ECHEC: ne joue pas"); return 1; }
    l.fondu(0.3);
    for (int i = 0; i < 10; ++i) { l.mettre_a_jour(); std::this_thread::sleep_for(std::chrono::milliseconds(100)); }
    if (l.joue()) { std::puts("ECHEC: le fondu n'a pas arrete"); return 1; }
    if (l.jouer("/inexistant/é.ogg", 0.5f, err)) { std::puts("ECHEC: fichier absent accepte"); return 1; }
    std::puts("OK test_fmod");
    return 0;
}
