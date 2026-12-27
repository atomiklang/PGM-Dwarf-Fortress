#!/bin/bash
# Tests C++ du plugin pgm-polices (dans le conteneur pgm-build-dfhack:22.04).
set -e
cd "$(dirname "$0")/amont"
g++-11 -std=c++20 -O1 -o /tmp/test_cp437 test_cp437.cpp && /tmp/test_cp437
POLICE=$(fc-list : file 2>/dev/null | grep -i -m1 "mono.*\.ttf" | cut -d: -f1)
[ -z "$POLICE" ] && POLICE=$(find /usr/share/fonts -name "*.ttf" 2>/dev/null | head -1)
[ -z "$POLICE" ] && POLICE=/w/polices/police-test.ttf
g++-11 -std=c++20 -O1 -o /tmp/test_conversion test_conversion.cpp && /tmp/test_conversion "$POLICE"
