#!/bin/bash
# Tests unitaires amont (sans DFHack), compilés avec g++-11 dans le conteneur.
cd build/src; mkdir -p /tmp/t; r=0
INC="-Isrc -Isrc/light -Isrc/glow -Isrc/sky -Isrc/weather -Isrc/game -Isrc/camera"
for t in test_light test_sky test_gameplay test_precip test_clouds test_water test_flames test_worker test_glow_choice test_grade test_camera_glide test_settings test_low_sun; do
  if g++-11 -std=c++20 -O1 -pthread $INC tests/$t.cpp -o /tmp/t/$t 2>/tmp/t/$t.err; then /tmp/t/$t >/tmp/t/$t.out 2>&1 && echo "OK $t" || { echo "ECHEC $t"; tail -5 /tmp/t/$t.out; r=1; }
  else echo "COMPIL $t"; head -5 /tmp/t/$t.err; fi
done; exit $r
