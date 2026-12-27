#!/bin/bash
# Tests C++ de la détection pgm-qualite (conteneur pgm-build-dfhack:22.04).
set -e
cd "$(dirname "$0")/amont"
g++-11 -std=c++20 -O1 -o /tmp/test_detection test_detection.cpp
/tmp/test_detection
