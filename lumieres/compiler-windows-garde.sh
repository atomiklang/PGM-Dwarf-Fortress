#!/bin/bash
# Compile les modules Windows en basse priorité et s'arrête dès qu'un jeu est lancé. Usage : ./compiler-windows-garde.sh [modules…]
cd "$(dirname "$0")"
# Un vrai jeu : lancé par Steam (« reaper SteamLaunch AppId= ») ou programme dwarfort. Une commande qui cite seulement un fichier d'un jeu ne compte pas.
jeu() { ps -eo pid=,comm=,args= | awk '($2=="reaper" && /SteamLaunch AppId=[0-9]+/) || $2=="dwarfort" {print substr($0,1,120); exit}'; }
j=$(jeu); [ -n "$j" ] && { echo "un jeu tourne : $j"; exit 3; }
./sources-modules.sh >/dev/null || exit 1
nice -n 15 podman run --rm --name pgm-win --cpus 3 --cpu-shares 128 -v "$PWD:/home/pgm/l:z" -v "$PWD/..:/w:z" -w /home/pgm/l localhost/pgm-build-msvc ./construire-tout-windows.sh "$@" & p=$!
while kill -0 $p 2>/dev/null; do
  j=$(jeu); if [ -n "$j" ]; then echo "jeu lancé, compilation arrêtée : $j"; podman stop -t 1 pgm-win >/dev/null 2>&1; wait $p; exit 3; fi
  sleep 3
done
wait $p
