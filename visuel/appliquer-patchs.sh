#!/bin/bash
# Copie amont/ dans build/src puis applique patchs/*.patch dans l'ordre ; échoue au moindre rejet.
set -e
cd "$(dirname "$0")"
rm -rf build/src; mkdir -p build; cp -r amont build/src
R=$(git rev-parse --show-prefix)
for p in patchs/*.patch; do (cd "$(git rev-parse --show-toplevel)" && git apply -p1 --directory="${R}build/src" "${R}$p") || { echo "ECHEC $p"; exit 1; }; done
echo "patchs appliqués : $(ls patchs/*.patch | wc -l)"
