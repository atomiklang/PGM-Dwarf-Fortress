#!/bin/bash
# Compile worldmap-zoom-render pour Linux dans l'arbre commun de lumieres (sources posées par lumieres/sources-modules.sh).
# Usage (hors sandbox), depuis lumieres : podman run --rm --cpus 2 -v "$PWD/..:/w:z" -w /w/lumieres localhost/pgm-build-dfhack:22.04 ../carte/construire-linux.sh
set -e
cmake -S dfhack-src -B build/linux >build/cmake-carte.log 2>&1 || { tail -20 build/cmake-carte.log; exit 1; }
cmake --build build/linux --target worldmap-zoom-render -j2 >build/ninja-carte.log 2>&1 || { tail -30 build/ninja-carte.log; exit 1; }
mkdir -p ../carte/sortie; cp "$(find build/linux -name 'worldmap-zoom-render.plug.so' | head -1)" ../carte/sortie/
echo OK carte/sortie/worldmap-zoom-render.plug.so
