#!/bin/bash
# Produit fenetre/style.css avec Tailwind (seulement à la fabrication). Usage : fabrique/style.sh <dossier de fabrication contenant node_modules>
set -e
F=$(cd "$1" && pwd); I=$(cd "$(dirname "$0")/../fenetre" && pwd)
sed "s#\./index.html#$I/index.html#; s#\./ui.js#$I/ui.js#" "$I/style.source.css" > "$F/entree.css"
cd "$F"; node node_modules/@tailwindcss/cli/dist/index.mjs -i entree.css -o "$I/style.css" --minify 2>&1 | tail -1
