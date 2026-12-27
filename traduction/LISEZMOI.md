# Traduction TradFr — sources

Seule source qui fait foi (depuis le 12/12/2026) :
- `linux/tradfr.c` : crochet Linux. Repris de `Dossiers/Traductions30/tradfr.c`, la version qui tournait dans le jeu (empreinte du .so : 9ebf37ed…).
- `windows/pgm-win.c` + `windows/moteur-texte.h` : crochet Windows. Repris de `Portage Windows30/source`. MinHook est dans `vendor/`.
- `donnees/` : dictionnaire et modèles copiés du jeu (cp850). Le dictionnaire du jeu reste la référence ; on recopie ici après chaque lot.

Anciennes copies archivées, à ne plus modifier :
- `Distribution/TradFR/translation-linux/source/tradfr.c` : plus ancienne, malgré sa date ;
- le .so de l'installateur PGM22 (9c96492d…) ;
- `Dossiers/Traductions30/avant/*`.

Compilation : skill `pgm-compiler-crochets` (`./build.sh` dans l'image Ubuntu 22.04).
Correctif du 12/12 : `malloc` non vérifié dans la recherche par préfixe (ligne ~729).
