#!/bin/bash
# Compile le plugin pgm-animations (pgm-motion v24 + patchs PGM) pour Windows x64, MSVC sous Wine.
# Usage (hors sandbox) : podman run --rm -v "$PWD:/home/pgm/l:z" -v "$PWD:/w:z" -w /home/pgm/l localhost/pgm-build-msvc  (le second montage /w sert au protoc de la compilation Linux) ./construire-windows.sh
set -e
export WINEDEBUG=-all
export WINEPREFIX=$PWD/build/wprefix   # préfixe Wine sur un volume : celui de l image refuse les fichiers temporaires de cl (D8037)
wineboot -u >/dev/null 2>&1   # démarre le serveur Wine une fois (sinon cl échoue en D8037)
SRC=${SRC:-build/src}
rm -rf dfhack-src/plugins/external/pgm-animations-src; mkdir -p dfhack-src/plugins/external
cp -r "$SRC" dfhack-src/plugins/external/pgm-animations-src
grep -q pgm-animations-src dfhack-src/plugins/external/CMakeLists.txt 2>/dev/null || echo 'add_subdirectory(pgm-animations-src)' >> dfhack-src/plugins/external/CMakeLists.txt
mkdir -p build/win
CC=cl CXX=cl cmake -S dfhack-src -B build/win -G Ninja -DCMAKE_SYSTEM_NAME=Windows -DCMAKE_BUILD_TYPE=Release -DDFHACK_NATIVE_BUILD_DIR=$PWD/build/linux \
  -DBUILD_PLUGINS=ON -DBUILD_DOCS=OFF -DBUILD_TESTS=OFF -DBUILD_STONESENSE=OFF -DBUILD_DFLAUNCH=OFF >build/win-cmake.log 2>&1 || { tail -30 build/win-cmake.log; exit 1; }
# Sous Wine, __has_include(<cxxabi.h>) répond vrai à tort (fichiers insensibles à la casse) : on force la branche MSVC de fmt.
sed -i 's/#if FMT_HAS_INCLUDE(<cxxabi.h>) || defined(__GLIBCXX__)/#if !defined(_MSC_VER) \&\& (FMT_HAS_INCLUDE(<cxxabi.h>) || defined(__GLIBCXX__))/' build/win/_deps/fmt-src/include/fmt/std.h
cmake --build build/win --target pgm-animations -j"$(nproc)" >build/win-ninja.log 2>&1 || { grep -m20 -B2 -A8 "error" build/win-ninja.log | tail -40; exit 1; }
mkdir -p sortie; cp "$(find build/win -name 'pgm-animations.plug.dll' | head -1)" sortie/pgm-animations.plug.dll
echo OK sortie/pgm-animations.plug.dll
