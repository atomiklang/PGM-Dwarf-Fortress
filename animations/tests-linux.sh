#!/bin/bash
# Tests unitaires (sans DFHack).
cd build/src; mkdir -p /tmp/t; r=0
for t in test_gait test_outil test_marques test_dessins; do [ -f $t.cpp ] || continue; g++-11 -std=c++17 -O2 -I. $t.cpp -o /tmp/t/$t && /tmp/t/$t && echo "OK $t" || { echo "ECHEC $t"; r=1; }; done; exit $r
