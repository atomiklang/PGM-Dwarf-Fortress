#!/bin/bash
# Rejoue un journal de textes (manquants.txt…) avec le dictionnaire de la Refonte : ./rejouer.sh fichier > resultat
set -eu
F=$(realpath "$1"); cd "$(dirname "$(realpath "$0")")"; W=$(mktemp -d); mkdir "$W/tradfr"
cp ../donnees/dictionnaire.csv ../donnees/modeles.txt "$W/tradfr/"
gcc -std=gnu11 -O2 -w -o "$W/rejouer" rejouer.c -ldl -l:libstdc++.so.6
cd "$W"; ./rejouer < "$F"
