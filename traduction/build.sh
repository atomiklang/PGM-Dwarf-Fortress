#!/bin/sh
# Compile les deux crochets de traduction. Linux : dans le conteneur Ubuntu 22.04 (glibc des joueurs).
set -eu
cd "$(dirname "$0")"
mkdir -p sortie
${CC:-gcc} -std=gnu11 -shared -fPIC -O2 -Wall -Wextra \
    -fstack-protector-strong -D_FORTIFY_SOURCE=2 \
    -Wl,-z,relro,-z,now,-z,noexecstack \
    -o sortie/libdfhooks_tradfr.so linux/tradfr.c -ldl -lstdc++
if command -v x86_64-w64-mingw32-gcc >/dev/null; then
  x86_64-w64-mingw32-gcc -D_WIN32_WINNT=0x0601 -std=gnu11 -O2 -Wall -Wextra -Wno-unused-function -shared -static-libgcc \
    -Ivendor/minhook/include -o sortie/dfhooks_pgm.dll windows/pgm-win.c \
    vendor/minhook/src/buffer.c vendor/minhook/src/hook.c vendor/minhook/src/trampoline.c vendor/minhook/src/hde/hde64.c -lbcrypt
  # même programme de comparaison que sous Linux (outils/rejouer.sh) : les deux sorties doivent être identiques
  x86_64-w64-mingw32-gcc -D_WIN32_WINNT=0x0601 -std=gnu11 -O2 -w -static-libgcc -Ivendor/minhook/include -o sortie/rejouer.exe outils/rejouer.c \
    vendor/minhook/src/buffer.c vendor/minhook/src/hook.c vendor/minhook/src/trampoline.c vendor/minhook/src/hde/hde64.c -lbcrypt
fi
