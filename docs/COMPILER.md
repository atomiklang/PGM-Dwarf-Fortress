# Build / Compiler

You only need this to change the native parts. Lua changes need no build.
Seulement utile pour changer les parties natives. Le Lua ne se compile pas.

**Tests**

```bash
luajit tests/lancer.lua
node --test installateur/tests/*.test.js
```

**DFHack source / Sources de DFHack.** Put DFHack 53.18-r1, with its submodules, in `lumieres/dfhack-src`. / Placez DFHack 53.18-r1, avec ses sous-modules, dans `lumieres/dfhack-src`.

**Linux plugins / Modules Linux.** Ubuntu 22.04 container, described in `lumieres/conteneur/Containerfile` (GCC, CMake, Ninja, SDL2). In each plugin folder / Dans chaque dossier de module : `./appliquer-patchs.sh` if present / s'il existe, then / puis `./construire-linux.sh`. Output / Résultat : `sortie/`.

**Windows plugins / Modules Windows.** MSVC under Wine, from `lumieres` / MSVC sous Wine, depuis `lumieres` : `./sources-modules.sh`, then / puis `./construire-tout-windows.sh`. Output / Résultat : `lumieres/sortie/windows/`.

**Translation hook / Crochet de traduction.** `traduction/build.sh` (GCC, and MinGW-w64 for Windows / et MinGW-w64 pour Windows).

**Installers / Installateurs.** `node installateur/fabrique/empaqueter.js linux|windows <work folder> <Electron downloads>`
