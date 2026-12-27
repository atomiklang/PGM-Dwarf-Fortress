#!/bin/bash
# Compile le plugin pgm-visuel-src (pgm-visuel + patchs PGM) pour Linux, dans le conteneur pgm-build-dfhack:22.04.
# Usage (hors sandbox) : podman run --rm -v "$PWD:/w:z" -w /w localhost/pgm-build-dfhack:22.04 ./construire-linux.sh
set -e
SRC=${SRC:-amont}
rm -rf dfhack-src/plugins/external/pgm-visuel-src; mkdir -p dfhack-src/plugins/external
cp -r "$SRC" dfhack-src/plugins/external/pgm-visuel-src
grep -q pgm-visuel-src dfhack-src/plugins/external/CMakeLists.txt 2>/dev/null || echo 'add_subdirectory(pgm-visuel-src)' >> dfhack-src/plugins/external/CMakeLists.txt
cmake -S dfhack-src -B build/linux -G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_C_COMPILER=gcc-11 -DCMAKE_CXX_COMPILER=g++-11 \
  -DBUILD_PLUGINS=ON -DBUILD_DOCS=OFF -DBUILD_TESTS=OFF -DBUILD_STONESENSE=OFF -DBUILD_DFLAUNCH=OFF >build/cmake.log
cmake --build build/linux --target pgm-visuel -j"$(nproc)" >build/ninja.log 2>&1 || { tail -40 build/ninja.log; exit 1; }
mkdir -p sortie; cp "$(find build/linux -name 'pgm-visuel.plug.so' | head -1)" sortie/pgm-visuel.plug.so
echo OK sortie/pgm-visuel.plug.so
