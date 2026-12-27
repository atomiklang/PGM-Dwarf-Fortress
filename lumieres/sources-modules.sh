#!/bin/bash
# Pose les sources à jour des sept modules dans dfhack-src/plugins/external (amont + patchs), pour la compilation Windows commune.
set -e
cd "$(dirname "$0")"; E=dfhack-src/plugins/external
for m in lumieres animations visuel polices musique qualite; do
  (cd "../$m" && ./appliquer-patchs.sh >/dev/null)
  d=pgm-$m-src; [ $m = lumieres ] && d=dflight
  rm -rf "$E/$d"; cp -r "../$m/build/src" "$E/$d"; rm -rf "$E/$d/.claude"
  grep -q "($d)" $E/CMakeLists.txt || echo "add_subdirectory($d)" >> $E/CMakeLists.txt
done
# Zoom de la carte du monde (nom d'origine gardé)
rm -rf "$E/worldmap-zoom-src"; cp -r ../carte/source "$E/worldmap-zoom-src"; rm -rf "$E/worldmap-zoom-src/.claude"
grep -q "(worldmap-zoom-src)" $E/CMakeLists.txt || echo "add_subdirectory(worldmap-zoom-src)" >> $E/CMakeLists.txt
echo "sources posées"
