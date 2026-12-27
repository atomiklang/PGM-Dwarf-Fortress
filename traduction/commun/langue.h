/* TradFr — langue au démarrage, commune aux crochets Linux et Windows.
 * tradfr/langue        : choix du joueur ("fr" ou "en"), réécrit à chaque bascule.
 * tradfr/langue-defaut : choix fait dans l'installateur.
 * Fichier absent, vide ou invalide : on garde la valeur par défaut, sans jamais planter. */
#ifndef TRADFR_LANGUE_H
#define TRADFR_LANGUE_H
#include <stdio.h>
#include <string.h>

/* Renvoie 1 pour "fr", 0 pour "en", sinon defaut. */
static int tradfr_langue_lire(const char *chemin, int defaut) {
    FILE *f = fopen(chemin, "rb");
    if (!f) return defaut;
    char b[16] = { 0 };
    size_t n = fread(b, 1, sizeof b - 1, f);
    fclose(f);
    size_t d = 0;
    while (d < n && (b[d] == ' ' || b[d] == '\t')) d++;
    while (n > d && (b[n-1] == '\n' || b[n-1] == '\r' || b[n-1] == ' ' || b[n-1] == '\t')) b[--n] = 0;
    if (!strcmp(b + d, "fr")) return 1;
    if (!strcmp(b + d, "en")) return 0;
    return defaut;
}

static void tradfr_langue_ecrire(const char *chemin, int fr) {
    FILE *f = fopen(chemin, "wb");
    if (!f) return;
    fputs(fr ? "fr\n" : "en\n", f);
    fclose(f);
}

/* Langue de départ : choix du joueur, sinon choix de l'installateur, sinon anglais. */
static int tradfr_langue_depart(const char *chemin_langue, const char *chemin_defaut) {
    return tradfr_langue_lire(chemin_langue, tradfr_langue_lire(chemin_defaut, 0));
}
#endif
