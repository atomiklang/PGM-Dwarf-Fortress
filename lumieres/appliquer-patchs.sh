#!/bin/bash
# Prépare build/src à partir d'amont/. Depuis le volet 12, nos correctifs sont directement dans amont/ :
# pour suivre Luca, fusion à trois voies (git merge-file) entre son ancienne version (AMONT), la nôtre et la nouvelle.
set -e
cd "$(dirname "$0")"
rm -rf build/src; mkdir -p build; cp -r amont build/src
