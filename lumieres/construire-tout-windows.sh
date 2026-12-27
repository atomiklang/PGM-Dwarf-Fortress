#!/bin/bash
# Compile les sept modules PGM (lumières, animations, visuel, polices, musique, qualité, carte) pour Windows x64, MSVC sous Wine.
# Les sources sont celles que les compilations Linux ont posées dans dfhack-src/plugins/external (lancer sources-modules.sh d'abord).
# Hors sandbox, depuis Refonte/tradfr/lumieres :
#   ./sources-modules.sh && podman run --rm --cpus 3 -v "$PWD:/home/pgm/l:z" -v "$PWD/..:/w:z" -w /home/pgm/l localhost/pgm-build-msvc ./construire-tout-windows.sh [modules…]
export WINEDEBUG=-all
export WINEPREFIX=$PWD/build/wprefix   # préfixe Wine sur un volume : celui de l'image refuse les fichiers temporaires de cl (D8037)
wineboot -u >/dev/null 2>&1            # démarre le serveur Wine une fois (sinon cl échoue en D8037)
mkdir -p build/win sortie/windows
CC=cl CXX=cl cmake -S dfhack-src -B build/win -G Ninja -DCMAKE_SYSTEM_NAME=Windows -DCMAKE_BUILD_TYPE=Release -DDFHACK_NATIVE_BUILD_DIR=$PWD/build/linux \
  -DBUILD_PLUGINS=ON -DBUILD_DOCS=OFF -DBUILD_TESTS=OFF -DBUILD_STONESENSE=OFF -DBUILD_DFLAUNCH=OFF >build/win-cmake.log 2>&1 || { tail -30 build/win-cmake.log; exit 1; }
# Sous Wine, __has_include(<cxxabi.h>) répond vrai à tort (fichiers insensibles à la casse) : on force la branche MSVC de fmt.
# Seulement si ce n'est pas déjà fait : changer la date de ce fichier ferait tout recompiler.
F=build/win/_deps/fmt-src/include/fmt/std.h
grep -q '#if !defined(_MSC_VER) && (FMT_HAS_INCLUDE(<cxxabi.h>)' $F || sed -i 's/#if FMT_HAS_INCLUDE(<cxxabi.h>) || defined(__GLIBCXX__)/#if !defined(_MSC_VER) \&\& (FMT_HAS_INCLUDE(<cxxabi.h>) || defined(__GLIBCXX__))/' $F
code=0
for m in ${@:-qualite visuel animations polices musique lumieres carte}; do
  n=pgm-$m; [ $m = carte ] && n=worldmap-zoom-render
  if cmake --build build/win --target $n -j3 >build/win-$m.log 2>&1; then
    cp "$(find build/win -name "$n.plug.dll" | head -1)" sortie/windows/ && echo "OK $n.plug.dll"
  else echo "ECHEC $n"; grep -m12 -A3 -E "error|FAILED" build/win-$m.log | cut -c1-300; code=1; fi
done
exit $code
