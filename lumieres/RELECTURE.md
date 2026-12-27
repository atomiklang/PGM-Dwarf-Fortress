# Relecture du plugin dflight (amont 351c772) — 13 déc. 2026

> 22/12/2026 : version 0.18 (0a4c616). Il n’y a plus de patchs : nos correctifs sont directement dans `amont/` (voir `git log`).

Relecture ciblée plantages (opus, lecture seule) : hooks, cycle de vie, fil de travail, liaison SDL, lecture de la carte, unités, icônes. Météo/ciel/D3D9 seulement survolés.

Bilan : code plutôt défensif. Fil de travail sur une copie des données lue pendant que le jeu est suspendu ; accès carte par les fonctions bornées de DFHack ; symboles SDL vérifiés ; arrêt propre (join du fil) ; conf écrite de façon atomique.

## Critique
Aucun.

## Important (→ patchs)
1. Identité du renderer SDL comparée par simple pointeur (glow_sdl.cpp:1149, dflight.cpp:1785, sprite.owner ~283) : un renderer recréé à la même adresse ferait réutiliser des textures mortes. → patch 0003 : tout relâcher quand la taille de fenêtre change ; à tester au banc (plein écran / redimensionnement).
2. Exceptions C++ pouvant remonter dans la boucle de rendu de DF (draw_overlay, update_lighting) → std::terminate. → patch 0002 : try/catch autour des corps de hooks, INTERPOSE_NEXT hors du try.
3. `pending_renderer` partagé entre fils sans synchronisation (dflight.cpp:1866-1887). → patch 0004 : std::atomic.
4. `cache.rel_map[slot][citizen]` non borné sur ses vraies dimensions (game/gameplay.cpp:318-322). → patch 0005 : bornes.

## Mineur (consigné, non corrigé)
5. Activation automatique au chargement → corrigé de toute façon par 0001.
6. Message « dflight.plug.dll » faux sous Linux (texte).
7. Icônes : `on_unload()` ne restaure pas les champs DF modifiés (dessin parasite possible, pas de plantage).
8. Saccade jusqu'à 250 ms au changement de niveau.
9. Lectures non synchronisées de window_x/y/z (artefact d'une image au pire).
10. Délai de 20 ms supposé à la fermeture.
11. D3D9 (Windows) à relire à part ; proposer `glow sdl` par défaut sous Windows aussi.
