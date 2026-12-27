# PGM [EN/FR] — Massive Overhaul for Dwarf Fortress

**Linux / Windows — full English / French translation — DFHack required**

[Steam Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=3841490386) · [Collection](https://steamcommunity.com/sharedfiles/filedetails/?id=3817551587) · [Downloads](https://github.com/atomiklang/PGM-Dwarf-Fortress/releases)

| | |
| --- | --- |
| ![Dynamic lights](docs/images/lights.gif) | ![World map](docs/images/world-map.gif) |
| ![University](docs/images/university.gif) | ![Realm, trade](docs/images/realm-trade.png) |

## English

PGM rebuilds Dwarf Fortress as one coherent mod: dynamic lighting and weather, smooth animations, world map, music, interface, quests, a university, strategy-style squads, and a realm to run with trade, loans, roads, missions and diplomacy. The whole game and the mods of the pack can be played in French.

**Play it.** Install Dwarf Fortress 53.18 and DFHack 53.18-r1, subscribe to the collection, close the game, then run the installer from the [downloads page](https://github.com/atomiklang/PGM-Dwarf-Fortress/releases). Pick Vanilla+ or Full Overhaul in DFHack's mod manager before you create a world.

**Find your way around**

| Folder | What is inside |
| --- | --- |
| `scripts_modinstalled/tradfr` | The mod itself, in Lua: `socle` (shared base), `modules` (one file per feature, each can be turned off) |
| `objects`, `graphics`, `sound`, `art` | Game data, sprites, sounds and the scripts that draw them |
| `lumieres`, `animations`, `visuel`, `polices`, `qualite`, `musique`, `carte` | DFHack plugins in C++: lighting, animations, visuals, fonts, item quality, music, world map |
| `traduction` | Native translation hook (C) and its dictionary |
| `installateur` | The installer for Linux and Windows (Electron) |
| `tests` | Lua tests, run outside the game |

Code names and comments are in French. Issues and pull requests are welcome in either language. See [how to build](docs/COMPILER.md).

**Free to use.** PGM is open source under the [MIT licence](LICENSE.txt): use it, modify it, share it. Just credit Atomiklang and keep the licence notice. Everyone whose work made PGM possible is named in the [credits](CREDITS.md).

## Français

PGM refait Dwarf Fortress en un seul mod cohérent : lumière et météo dynamiques, animations fluides, carte du monde, musiques, interface, quêtes, université, escouades façon jeu de stratégie, et un royaume à gérer avec commerce, prêts, routes, missions et diplomatie. Tout le jeu et les mods du pack se jouent en français.

**Jouer.** Installez Dwarf Fortress 53.18 et DFHack 53.18-r1, abonnez-vous à la collection, fermez le jeu, puis lancez l'installateur de la [page de téléchargement](https://github.com/atomiklang/PGM-Dwarf-Fortress/releases). Choisissez Vanilla+ ou Full Overhaul dans le gestionnaire de mods de DFHack avant de créer un monde.

**S'y retrouver**

| Dossier | Contenu |
| --- | --- |
| `scripts_modinstalled/tradfr` | Le mod, en Lua : `socle` (base commune), `modules` (un fichier par fonction, chacune peut être coupée) |
| `objects`, `graphics`, `sound`, `art` | Données du jeu, images, sons, et les scripts qui les dessinent |
| `lumieres`, `animations`, `visuel`, `polices`, `qualite`, `musique`, `carte` | Modules DFHack en C++ : lumières, animations, visuels, polices, qualité des objets, musique, carte du monde |
| `traduction` | Le crochet de traduction (C) et son dictionnaire |
| `installateur` | L'installateur Linux et Windows (Electron) |
| `tests` | Tests Lua, lancés hors du jeu |

Signalements et propositions bienvenus, en français ou en anglais. Voir [comment compiler](docs/COMPILER.md).

**Libre d'utilisation.** PGM est open source, sous [licence MIT](LICENSE.txt) : utilisez-le, modifiez-le, partagez-le. Créditez seulement Atomiklang et gardez la notice de licence. Toutes les personnes dont le travail a rendu PGM possible sont nommées dans les [crédits](CREDITS.md).
