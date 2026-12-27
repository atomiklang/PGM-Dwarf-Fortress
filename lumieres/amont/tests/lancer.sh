#!/bin/bash
# Lance un test C++ autonome de dflight dans le conteneur : ./tests/lancer.sh glow_choice
cd "$(dirname "$0")/.."
podman run --rm -v "$PWD:/w:z" -w /w localhost/pgm-build-dfhack:22.04 bash -c "g++-11 -std=c++20 -O1 -Isrc \$(printf -- \"-Isrc/%s \" glow light sky weather game camera) tests/test_$1.cpp -o /tmp/pgm_test && /tmp/pgm_test"
