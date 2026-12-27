#!/bin/bash
# Tests C++ du plugin pgm-musique (conteneur pgm-build-dfhack:22.04, copie de libfmod et d un .ogg du jeu dans build/essai).
set -e
cd "$(dirname "$0")/amont"
g++-11 -std=c++20 -O1 -o /tmp/test_fmod test_fmod.cpp -ldl -lpthread
/tmp/test_fmod /w/musique/build/essai/libfmod.so.14 /w/musique/build/essai/test.ogg
