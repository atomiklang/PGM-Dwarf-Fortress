/* Tests de commun/langue.h : lecture et écriture de tradfr/langue. */
#include <stdio.h>
#include <string.h>
#include "../commun/langue.h"
static int echecs = 0;
#define VERIFIE(c) do { if (!(c)) { printf("ECHEC ligne %d : %s\n", __LINE__, #c); echecs++; } } while (0)
static void ecrire(const char *p, const char *s) { FILE *f = fopen(p, "wb"); fputs(s, f); fclose(f); }
int main(void) {
    const char *p = "test-langue.tmp";
    ecrire(p, "fr\n");          VERIFIE(tradfr_langue_lire(p, 0) == 1);
    ecrire(p, "en");            VERIFIE(tradfr_langue_lire(p, 1) == 0);
    ecrire(p, "  fr \r\n");     VERIFIE(tradfr_langue_lire(p, 0) == 1);
    ecrire(p, "klingon");       VERIFIE(tradfr_langue_lire(p, 0) == 0);
    VERIFIE(tradfr_langue_lire(p, 1) == 1);                 /* invalide -> défaut */
    ecrire(p, "");              VERIFIE(tradfr_langue_lire(p, 1) == 1);
    remove(p);                  VERIFIE(tradfr_langue_lire(p, 0) == 0);   /* absent -> défaut */
    VERIFIE(tradfr_langue_lire(p, 1) == 1);
    tradfr_langue_ecrire(p, 1); VERIFIE(tradfr_langue_lire(p, 0) == 1);
    tradfr_langue_ecrire(p, 0); VERIFIE(tradfr_langue_lire(p, 1) == 0);
    remove(p);
    /* langue de départ : tradfr/langue, sinon langue-defaut, sinon anglais */
    const char *q = "test-defaut.tmp";
    remove(p); remove(q);       VERIFIE(tradfr_langue_depart(p, q) == 0);
    ecrire(q, "fr\n");          VERIFIE(tradfr_langue_depart(p, q) == 1);
    ecrire(p, "en\n");          VERIFIE(tradfr_langue_depart(p, q) == 0);
    remove(p); remove(q);
    printf(echecs ? "ECHECS %d\n" : "OK\n", echecs);
    return echecs != 0;
}
